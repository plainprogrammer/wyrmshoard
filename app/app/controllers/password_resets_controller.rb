# Password reset by email (spec 126): asking for a link and setting a new password with it. It needs no sign-in and exists
# only where the instance can send mail and knows its own address. No answer says whether an address has an account: a
# request for a link looks it up once and queues one job, whichever it is, and the job does the rest. A new password is
# set by {PasswordReset::Change}; a GET changes nothing, so a mail scanner that follows the link does no harm.
#
# @see file:tenancy-and-accounts.md
class PasswordResetsController < ApplicationController
  # Rails states each request's run time, and a request over a limit does less work, so no answer states it (AC-4.10).
  # Prepended, so the first-run redirect says nothing either; Rack::Runtime keeps a header that is already set.
  prepend_before_action { response.headers["x-runtime"] = "0" }
  # Raised, a refused forgery token would be answered past that header; it is answered here with Rails' own page for it.
  rescue_from ActionController::InvalidAuthenticityToken do
    render file: Rails.public_path.join("422.html"), status: :unprocessable_content, layout: false
  end
  allow_unauthenticated_access
  acts_on_no_collection
  before_action :require_password_reset
  before_action :redirect_signed_in_users, only: %i[new create]
  before_action :no_store
  before_action :resume_session, only: %i[edit update] # so that a change can sign this browser out
  include PasswordResetLimits # after the gates, so a request they turn away counts nothing

  def new
  end

  def create
    user = User.find_by(email_address: submitted_address)
    PasswordReset::DeliveryJob.perform_later(user&.id, Time.current) do |job|
      # A failed queue insert returns false; unraised, it would be answered as if a link were on its way.
      # A `before_enqueue` that aborts leaves no error to raise.
      unless job.successfully_enqueued?
        raise job.enqueue_error || ActiveJob::EnqueueError.new("password reset job was not queued")
      end
    end
    answer_as_sent
  end

  # The token is in the link's fragment, which the browser keeps to itself, so the page starts with an empty field.
  def edit
  end

  def update
    change = PasswordReset::Change.new(token: params[:token], password: params[:password],
      password_confirmation: params[:password_confirmation])

    case change.save
    when :changed then answer_as_changed
    when :dead_link then refuse_dead_link
    when :invalid then refuse_password(change)
    end
  end

  private
    def require_password_reset
      head :not_found unless PasswordReset.available?
    end

    def answer_as_sent
      redirect_to new_session_path, status: :see_other,
        notice: "If an account uses that address, a link to set a new password is on its way to it."
    end

    # The change has ended the user's sessions; this browser's ends too, whoever it was signed in as (spec 126 decision 5).
    def answer_as_changed
      terminate_session
      redirect_to new_session_path, status: :see_other, notice: "Your password is changed. Sign in with the new one."
    end

    def refuse_dead_link
      @dead_link = true
      flash.now[:alert] = "That link has expired or has already been used."
      render :edit, status: :unprocessable_content
    end

    # Keeps the token in the form, so the person can try another password with the same link.
    def refuse_password(change)
      @token = change.token
      @user = change.user
      render :edit, status: :unprocessable_content
    end

    def refuse_reset_request
      @email_address = submitted_address
      refuse_as_too_many(:new)
    end

    def refuse_password_change
      @token = PasswordReset.token_in(params[:token])
      refuse_as_too_many(:edit)
    end

    def refuse_as_too_many(page)
      flash.now[:alert] = "Too many attempts. Try again in a few minutes."
      render page, status: :too_many_requests
    end
end

# Confirming the address of an account made by public sign-up (spec 175): the "Check your email" page, "Send again" and
# the page the link opens. It needs no sign-in and exists only while confirmation is on. No answer says whether an address
# has an account: "Send again" looks it up once and queues one job, whichever it is, and the job does the rest. The link is
# used by {EmailConfirmation::Attempt}; a GET changes nothing, so a mail scanner that follows the link does no harm.
#
# @see file:tenancy-and-accounts.md
class EmailConfirmationsController < ApplicationController
  include UntimedAnswers
  untimed
  allow_unauthenticated_access
  acts_on_no_collection
  before_action :require_confirmation
  before_action :redirect_signed_in_users, only: %i[show create]
  before_action :no_store
  before_action :require_mail, only: :create # before the limits: nothing can be sent, so nothing counts
  include EmailConfirmationLimits # after the gates, so a request they turn away counts nothing
  limit_resends only: :create
  limit_confirmations only: :update

  def show
  end

  def create
    user = User.find_by(email_address: submitted_address)
    kind = user && !user.unconfirmed? ? "registered" : "confirmation"
    EmailConfirmation::DeliveryJob.enqueue!(kind, user&.id)
    answer_as_sent
  end

  # The token is in the link's fragment, which the browser keeps to itself, so the page starts with an empty field.
  def edit
  end

  def update
    attempt = EmailConfirmation::Attempt.new(token: params[:token], password: params[:password])

    case attempt.save
    when :confirmed then answer_as_confirmed(attempt.session)
    when :dead_link then refuse_dead_link
    when :wrong_password then refuse_password(attempt.token)
    end
  end

  private
    def require_confirmation
      head :not_found unless EmailConfirmation.on?
    end

    # A 303 here, on the `POST` as on the page (spec 175, Interface Contracts).
    def redirect_signed_in_users
      redirect_to collection_path, status: :see_other if authenticated?
    end

    def require_mail
      redirect_to email_confirmation_path, status: :see_other unless EmailConfirmation.can_send?
    end

    def answer_as_sent
      redirect_to email_confirmation_path, status: :see_other, notice: "If that address can be used, we've sent it again."
    end

    # This browser's session ends, whoever it was signed in as, and the confirmed user's takes its place. A page asked for
    # before is dropped, as sign-up drops it.
    def answer_as_confirmed(new_session)
      resume_session
      terminate_session
      adopt_session(new_session)
      session.delete(:return_to_after_authenticating)
      redirect_to collection_path, status: :see_other, notice: "Your email is confirmed."
    end

    def refuse_dead_link
      @dead_link = true
      flash.now[:alert] = "That link has expired or has already been used."
      render :edit, status: :unprocessable_content
    end

    # Keeps the token in the form, so the person can try another password with the same link.
    def refuse_password(token)
      @token = token
      @wrong_password = true
      flash.now[:alert] = "Password is incorrect."
      render :edit, status: :unprocessable_content
    end

    def refuse_confirmation
      @token = EmailConfirmation.token_in(params[:token])
      flash.now[:alert] = "Too many attempts. Try again in a few minutes."
      render :edit, status: :too_many_requests
    end

    def refuse_resend
      @email_address = submitted_address
      flash.now[:alert] = "Too many attempts. Try again later."
      render :show, status: :too_many_requests
    end

    # The address the request sent. A parameter that isn't a string is blank (spec 175 FR-1): handed to the lookup, a
    # list of addresses would find a user.
    def submitted_address = params[:email_address].is_a?(String) ? params[:email_address] : ""
end

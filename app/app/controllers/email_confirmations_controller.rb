# Confirming the address of an account made by public sign-up (spec 175): the "Check your email" page and "Send again".
# It needs no sign-in and exists only while confirmation is on. No answer says whether an address has an account: "Send
# again" looks it up once and queues one job, whichever it is, and the job does the rest.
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

  def show
  end

  def create
    user = User.find_by(email_address: submitted_address)
    kind = user && !user.unconfirmed? ? "registered" : "confirmation"
    EmailConfirmation::DeliveryJob.enqueue!(kind, user&.id)
    answer_as_sent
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

    def refuse_resend
      @email_address = submitted_address
      flash.now[:alert] = "Too many attempts. Try again later."
      render :show, status: :too_many_requests
    end

    # The address the request sent. A parameter that isn't a string is blank (spec 175 FR-1): handed to the lookup, a
    # list of addresses would find a user.
    def submitted_address = params[:email_address].is_a?(String) ? params[:email_address] : ""
end

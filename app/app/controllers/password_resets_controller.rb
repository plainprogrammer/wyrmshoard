# Password reset by email (spec 126): asking for a link. It needs no sign-in and exists only where the instance can send
# mail and knows its own address. No answer says whether an address has an account: the request looks it up once and
# queues one job, whichever it is, and the job does the rest.
#
# @see file:tenancy-and-accounts.md
class PasswordResetsController < ApplicationController
  # Rails states each request's run time, and a request over a limit does less work, so no answer states it (AC-4.10).
  # Prepended, so the first-run redirect says nothing either; Rack::Runtime keeps a header that is already set.
  prepend_before_action { response.headers["x-runtime"] = "0" }
  allow_unauthenticated_access
  before_action :require_password_reset
  before_action :redirect_signed_in_users, only: %i[new create]
  before_action :no_store
  include PasswordResetLimits # after the gates, so a request they turn away counts nothing

  def new
  end

  def create
    user = User.find_by(email_address: submitted_address)
    PasswordReset::DeliveryJob.perform_later(user&.id, Time.current) do |job|
      # A failed queue insert returns false; unraised, it would be answered as if a link were on its way.
      raise job.enqueue_error unless job.successfully_enqueued?
    end
    answer_as_sent
  end

  private
    def require_password_reset
      head :not_found unless PasswordReset.available?
    end

    def answer_as_sent
      redirect_to new_session_path, status: :see_other,
        notice: "If an account uses that address, a link to set a new password is on its way to it."
    end

    def refuse_reset_request
      @email_address = submitted_address
      flash.now[:alert] = "Too many attempts. Try again in a few minutes."
      render :new, status: :too_many_requests
    end
end

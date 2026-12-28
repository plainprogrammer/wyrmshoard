# Sign-up. Where an address must be confirmed (spec 175), a submission after the first user's signs nobody in: it
# makes a waiting account, or nothing for an address in use, and answers both with the "Check your email" page.
# Otherwise it signs the new user in (spec 004).
#
# @see file:tenancy-and-accounts.md
class RegistrationsController < ApplicationController
  include UntimedAnswers
  acts_on_no_collection
  allow_before_first_user
  allow_unauthenticated_access
  untimed only: :create, if: -> { EmailConfirmation.on? }
  before_action :redirect_signed_in_users
  include ClientCap # after the gate, so a request it turns away counts nothing
  # Before the limits of confirmation, which count a submission only when its fields are acceptable.
  before_action :build_waiting_registration, only: :create, if: :confirming?
  include EmailConfirmationLimits
  limit_sign_ups only: :create, if: -> { @registration&.acceptable? }

  def new
    @first_user = !User.exists?
    @registration = Registration.new({}) if Registration.open?
  end

  def create
    return create_waiting if confirming?

    attributes = registration_params
    # Asked before a Registration is built, which digests the password. `save` asks again inside its write, and decides.
    return render :new, status: :unprocessable_content unless Registration.open?

    @registration = Registration.new(attributes)
    if (user = @registration.save)
      # No session when the password was changed, or the user deleted, since the save: they are sent to sign in (#561).
      signed_in = start_new_session_for(user)
      # Sign-up lands in the collection; a catalog page a visitor opened first isn't where a later sign-in goes (spec 023).
      session.delete(:return_to_after_authenticating)
      redirect_to signed_in ? collection_path : new_session_path, status: :see_other
    else
      @first_user = !User.exists? && !@registration.closed?
      render :new, status: :unprocessable_content
    end
  end

  private
    def registration_params = params.expect(user: Registration::PERMITTED)

    # Whether this submission is one whose address must be confirmed: the first user's never is (spec 175 AC-5.3).
    def confirming? = EmailConfirmation.on? && User.exists?

    # No Registration, so no password digest, while sign-up is closed.
    def build_waiting_registration
      attributes = registration_params
      @registration = Registration.new(attributes) if Registration.open?
    end

    def create_waiting
      return render :new, status: :unprocessable_content unless @registration&.acceptable?

      answer = @registration.save_unconfirmed
      return render :new, status: :unprocessable_content if answer == :closed

      # After the write has committed, so the job finds the user.
      EmailConfirmation::DeliveryJob.enqueue!(*answer)
      answer_as_sent
    end

    # What an accepted sign-up answers, and one over its address's limit.
    def answer_as_sent
      redirect_to email_confirmation_path, status: :see_other
    end

    # What the address's limits are counted under; the limits run only with a Registration built.
    def submitted_address = @registration.user.email_address.to_s

    # The answer past the cap: the form as sent, or the closed message.
    def refuse_over_cap
      @registration = Registration.new(name_and_email) if Registration.open?
      refuse_as_too_many("Too many attempts. Try again in a few minutes.")
    end

    # The answer past a limit of confirmation's, with the form as sent: the Registration is already built.
    def refuse_sign_up = refuse_as_too_many("Too many attempts. Try again later.")

    def refuse_as_too_many(message)
      flash.now[:alert] = message
      @first_user = !User.exists?
      render :new, status: :too_many_requests
    end

    # What a refused form is drawn with. No password is among them, since a Registration given one digests it. Read
    # leniently, so that a submission of any shape gets the 429.
    def name_and_email
      sent = params[:user]
      sent.is_a?(ActionController::Parameters) ? sent.slice(:name, :email_address).permit(:name, :email_address) : {}
    end
end

class RegistrationsController < ApplicationController
  acts_on_no_collection
  allow_before_first_user
  allow_unauthenticated_access
  before_action :redirect_signed_in_users
  include ClientCap # after the gate, so a request it turns away counts nothing

  def new
    @first_user = !User.exists?
    @registration = Registration.new({}) if Registration.open?
  end

  def create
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

    # The answer past the cap: the form as sent, or the closed message.
    def refuse_over_cap
      flash.now[:alert] = "Too many attempts. Try again in a few minutes."
      @first_user = !User.exists?
      @registration = Registration.new(name_and_email) if Registration.open?
      render :new, status: :too_many_requests
    end

    # What a refused form is drawn with. No password is among them, since a Registration given one digests it. Read
    # leniently, so that a submission of any shape gets the 429.
    def name_and_email
      sent = params[:user]
      sent.is_a?(ActionController::Parameters) ? sent.slice(:name, :email_address).permit(:name, :email_address) : {}
    end
end

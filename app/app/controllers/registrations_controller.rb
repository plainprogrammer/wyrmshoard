class RegistrationsController < ApplicationController
  acts_on_no_collection
  allow_before_first_user
  allow_unauthenticated_access
  before_action :redirect_signed_in_users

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
end

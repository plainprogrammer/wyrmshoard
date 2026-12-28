class SessionsController < ApplicationController
  acts_on_no_collection
  allow_unauthenticated_access only: %i[new create]
  before_action :redirect_signed_in_users, only: %i[new create]
  include ClientCap # before the limit per email, so an attempt that one refuses counts for the client too
  rate_limit to: 10, within: 3.minutes, only: :create,
    store: Rails.application.config.x.sign_in_rate_limit_store || Rails.cache,
    by: -> { "#{client_key}|#{params[:email_address].to_s.strip.downcase}" },
    with: -> { refuse_over_cap }

  def new
  end

  def create
    user = User.authenticate_by(email_address: params[:email_address].to_s, password: params[:password].to_s)
    # A password changed since it was checked makes no session, and is answered as a wrong one (#561). So is a waiting
    # account (spec 175 decision 2), asked first so that it runs no statement a wrong password doesn't.
    if user && !user.held_back? && start_new_session_for(user)
      redirect_to after_authentication_url, status: :see_other
    else
      render_new("Email or password is incorrect.", :unprocessable_content)
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end

  private
    # The answer past either limit on attempts.
    def refuse_over_cap = render_new("Too many attempts. Try again in a few minutes.", :too_many_requests)

    # The way every failed sign-in is answered. While confirmation is on each says how to get the link again, whatever
    # refused it, so the words tell no address from another (spec 175 decision 2).
    def render_new(message, status)
      flash.now[:alert] = message
      @confirmation_help = EmailConfirmation.on?
      render :new, status:
    end
end

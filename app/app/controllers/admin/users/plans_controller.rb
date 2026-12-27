# Spec 162 Story 1: the plan of the household a user is in, seen and set by an admin, in hosted mode only (the routes).
# The request names the user and never a household; the household is read from their membership, and the save reads it
# again inside its write ({Household.set_plan_of}). Nothing a collection holds is read.
class Admin::Users::PlansController < ApplicationController
  include AdminOnly

  before_action :set_user

  def edit
    @household = @user.membership.household
    load_members
  end

  def update
    @household = Household.set_plan_of(@user, plan_key: params[:plan_key], stamp: params[:household_stamp])
    return redirect_to(edit_admin_user_plan_path(@user), alert: stale_alert, status: :see_other) unless @household
    if @household.errors.any?
      load_members
      return render(:edit, status: :unprocessable_content)
    end

    redirect_to admin_users_path, notice: "Changed #{@household.name} to the #{@household.plan.name} plan.", status: :see_other
  end

  private
    def set_user = @user = User.find(params[:user_id])

    # In the household page's order.
    def load_members = @members = @household.memberships.includes(:user).order(:created_at, :id).map(&:user)

    def stale_alert = "That household changed after the page was opened, so nothing was changed."
end

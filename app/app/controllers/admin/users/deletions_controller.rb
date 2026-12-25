# The no-script confirmation page for deleting a user (spec 004 FR-5, AC-5.4), saying when their household goes with them
# (spec 131 decision 5), or why they can't be deleted (spec 120 decision 14, spec 123 decision 11).
class Admin::Users::DeletionsController < ApplicationController
  include AdminOnly

  def new
    @user = User.find(params[:user_id])
    @stranded = @user.members_stranded_by_delete
    @collection_stranded = @user.household_collection_stranded_by_delete?
    @only_member = @user.only_member_of_household?
  end
end

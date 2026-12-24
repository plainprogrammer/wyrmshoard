# The no-script confirmation page for deleting a user (spec 004 FR-5, AC-5.4), or why they can't be (spec 120 decision 14).
class Admin::Users::DeletionsController < ApplicationController
  include AdminOnly

  def new
    @user = User.find(params[:user_id])
    @stranded = @user.members_stranded_by_delete
  end
end

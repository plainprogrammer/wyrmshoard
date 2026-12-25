# Spec 130 decisions 2 and 4: a manager makes a member a manager, the confirmation and then its button. The member is named
# by a user's id, which `Household::Roles` looks up only among the members of the signed-in user's own household, so every
# other id is a 404, as is every request of whoever isn't a manager. Nothing else is read from the request.
class Households::Members::PromotionsController < ApplicationController
  acts_on_no_collection

  # Renders the question about a plain member. A manager who names another manager is sent to the household page with no
  # message: what was asked for is so already.
  def new
    @member = Household::Roles.new(user: Current.user).promotable(params[:member_id])
    redirect_to household_path, status: :see_other unless @member
  end

  # Promotes and says so, asking again inside the write. A member who is a manager by then is answered as {#new} answers
  # one; an actor demoted, or a member gone, since the page was drawn is a 404 with nothing written (spec 130 AC-1.8).
  def create
    promoted = Household::Roles.new(user: Current.user).promote!(params[:member_id])
    redirect_to household_path, notice: ("#{promoted.name} is now a manager." if promoted), status: :see_other
  end
end

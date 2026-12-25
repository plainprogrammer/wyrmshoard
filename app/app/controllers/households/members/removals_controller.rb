# Spec 122 decision 5, the first step of a removal: the confirmation. It writes nothing; `Households::MembersController`
# removes, and asks again inside its write.
class Households::Members::RemovalsController < ApplicationController
  acts_on_no_collection

  # Renders the question about a member the signed-in user may remove; any other id is a 404 (spec 122 AC-2.5, AC-2.6).
  def new
    leaving = Household::Leaving.new(user: Current.user)
    @member = leaving.removable(params[:member_id])
    @household_name = leaving.household_name
  end
end

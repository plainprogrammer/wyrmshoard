# Spec 120 decision 11: the signed-in user's own household. No request names a household or a membership.
# (`Households::MembersController` names a member of it by a user's id, spec 122.)
class HouseholdsController < ApplicationController
  include ShowsHousehold
  acts_on_no_collection

  def show = render_household_page
end

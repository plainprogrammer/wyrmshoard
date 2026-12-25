# Spec 120 decision 11: the signed-in user's own household. No request names a household or a membership.
# (A removal and a promotion, under `Households::Members`, name a member of it by a user's id, specs 122 and 130.)
class HouseholdsController < ApplicationController
  include ShowsHousehold
  acts_on_no_collection

  def show = render_household_page
end

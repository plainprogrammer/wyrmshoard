# Spec 120 decision 11: the signed-in user's own household. No request names a household or a membership.
class HouseholdsController < ApplicationController
  include ShowsHousehold

  def show = render_household_page
end

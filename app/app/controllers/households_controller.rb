# Spec 120 decision 11: the signed-in user's own household. No request names a household, a membership or a user.
class HouseholdsController < ApplicationController
  include ShowsHousehold

  def show = render_household_page
end

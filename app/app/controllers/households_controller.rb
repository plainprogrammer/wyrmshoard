# The signed-in user's own household: its page (spec 120 decision 11) and, for a manager of it, its name (spec 143). No
# request names a household or a membership. (A removal and a promotion, under `Households::Members`, name a member of it
# by a user's id, specs 122 and 130.)
class HouseholdsController < ApplicationController
  include ShowsHousehold
  acts_on_no_collection

  def show = render_household_page

  # The Rename page (spec 143 decision 2), a manager's: 404 for anyone else. It asks for the role alone, so a manager who
  # is alone reaches it though their household page names no household (ruling P2).
  def edit
    membership = Current.user.membership
    raise ActiveRecord::RecordNotFound unless membership.manager?

    @household = membership.household
  end

  # Renames and says so. The role is asked inside the write ({Household.rename_by}), so nothing is read here first and
  # whoever is no manager by then gets the 404. The name is the only value read from the request.
  def update
    @household = Household.rename_by(Current.user, params.expect(household: [ :name ])[:name])
    raise ActiveRecord::RecordNotFound unless @household
    return render(:edit, status: :unprocessable_content) if @household.errors.any?

    redirect_to household_path, notice: "Renamed the household to #{@household.name}.", status: :see_other
  end
end

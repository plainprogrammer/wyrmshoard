# Spec 130 decisions 3, 4 and 7: a manager stops being one, the confirmation and then its button. No request names a
# household or a membership: the role is the signed-in user's own, and `Household::Roles` reads it again inside its write.
class Households::Memberships::DemotionsController < ApplicationController
  acts_on_no_collection

  # Renders the question, or the refusal page to the only manager of a household with others (ruling P3); a plain member and
  # a person alone have no role to give up and go to the household page.
  def new
    answer = Household::Roles.new(user: Current.user).check_step_down
    return redirect_to(household_path, status: :see_other) if answer == :nothing

    @only_manager = answer == :only_manager
  end

  # Steps down and says so. The only manager is sent to the page that says why not, and whoever has nothing to give up, as a
  # second send of the button finds them, to the household page with nothing to say (spec 130 decision 7).
  def create
    case Household::Roles.new(user: Current.user).step_down!
    when :stepped_down then redirect_to household_path, notice: "You're no longer a manager.", status: :see_other
    when :only_manager then redirect_to new_household_membership_demotion_path, status: :see_other
    else redirect_to household_path, status: :see_other
    end
  end
end

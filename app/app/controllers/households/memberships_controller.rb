# The signed-in user's own membership: the second step of a join (spec 120 decisions 7 to 9) and of leaving (spec 122
# decision 5), each the confirmation's button. `Household::Joining` and `Household::Leaving` read their preconditions
# again inside their writes, so what changed since the first step is answered here.
class Households::MembershipsController < ApplicationController
  include JoinAnswers
  include JoinAttemptLimit
  acts_on_no_collection

  # Joins the household the entered code is for, or answers the refusal.
  def create
    joining = Household::Joining.new(user: Current.user, code: entered_code)
    outcome = joining.join!
    return answer_refusal(joining, outcome) unless outcome == :joined

    redirect_to household_path, notice: "You joined #{joining.household.name}.", status: :see_other
  end

  # Leaves the household. The only manager is sent to the page that says why not, and a person who is alone, as a second
  # send of the button finds them, to the household page with nothing to say (spec 122 AC-1.7, AC-1.9).
  def destroy
    leaving = Household::Leaving.new(user: Current.user)
    case leaving.leave!
    when :left then redirect_to household_path, notice: left_line(leaving.household_name), status: :see_other
    when :only_manager then redirect_to new_household_membership_removal_path, status: :see_other
    else redirect_to household_path, status: :see_other
    end
  end

  private
    # What the leaver reads on the household page. A session that was in the household collection is told it is in its own
    # in the same line, which uses its sentence up (spec 123 decision 15).
    def left_line(household_name) = [ "You left #{household_name}.", claim_working_collection_notice ].compact.join(" ")
end

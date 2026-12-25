# Spec 120 decisions 7 to 9, the second step of a join: the confirmation's button. `Household::Joining` reads the person
# and the code again inside its write, so what changed since the first step is answered here.
class Households::MembershipsController < ApplicationController
  include JoinAnswers
  include JoinAttemptLimit
  acts_on_no_collection

  def create
    joining = Household::Joining.new(user: Current.user, code: entered_code)
    outcome = joining.join!
    return answer_refusal(joining, outcome) unless outcome == :joined

    redirect_to household_path, notice: "You joined #{joining.household.name}.", status: :see_other
  end
end

# Spec 120 decision 7, the first step of a join: checks the person and the code, and asks. Writes nothing. The code came in
# the body and goes on in the confirmation's hidden field, never in a URL.
class Households::JoinConfirmationsController < ApplicationController
  include JoinAnswers
  include JoinAttemptLimit

  def create
    no_store # the page holds the code (decision 5)
    joining = Household::Joining.new(user: Current.user, code: entered_code)
    outcome = joining.check
    return answer_refusal(outcome) unless outcome == :ready

    @household = joining.household
    @code = entered_code
  end
end

# Spec 120 decision 7, the first step of a join: checks the person and the code, and asks. Writes nothing. The code came in
# the body and goes on in the confirmation's hidden field, never in a URL.
class Households::JoinConfirmationsController < ApplicationController
  include JoinAnswers
  include JoinAttemptLimit
  acts_on_no_collection

  # The code form is a full-page POST, so the browser's history holds this address, and Back or reload asks for it with a
  # GET that has no code to show: the household page is the answer (spec 120 decision 7). It reads nothing and counts no attempt.
  def show = redirect_to(household_path)

  def create
    no_store # the page holds the code (decision 5)
    joining = Household::Joining.new(user: Current.user, code: entered_code)
    outcome = joining.check
    return answer_refusal(joining, outcome) unless outcome == :ready

    @household = joining.household
    @code = entered_code
  end
end

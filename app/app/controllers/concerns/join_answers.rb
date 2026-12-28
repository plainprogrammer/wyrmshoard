# What a refused join says, for both of its steps (spec 120 decisions 8 and 10), so they refuse alike and the words are in
# one place. An unknown, expired, withdrawn or used code reads the same.
module JoinAnswers
  extend ActiveSupport::Concern
  include ShowsHousehold

  # The alert for a person whose household has other members: it says nothing about the code, which isn't read.
  NOT_ALONE = "Nothing was changed. You're already in a household with other members.".freeze
  # What goes under the code field, by `Household::Joining`'s outcome.
  CODE_ERRORS = {
    invalid: "That code isn't valid. Ask for a new one.",
    own_household: "That code is for your own household.",
    full: "That household is full. Ask its manager."
  }.freeze

  private
    # The one thing a join takes from a request (spec 120 AC-2.12).
    def entered_code = params[:invitation_code].to_s

    # Back to the page with the alert; the page that says the household collection isn't empty, with what it holds (spec
    # 123 decision 11); or the household page with the error under the field, which keeps what was entered.
    def answer_refusal(joining, outcome)
      case outcome
      when :not_alone
        redirect_to household_path, alert: NOT_ALONE, status: :see_other
      when :not_empty
        @holdings = joining.holdings
        render "households/not_empty", status: :unprocessable_content
      else
        render_household_page(status: :unprocessable_content, code_error: CODE_ERRORS.fetch(outcome), code: entered_code)
      end
    end
end

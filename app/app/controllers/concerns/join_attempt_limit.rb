# Refuses trying many invitation codes (spec 120 decision 10): every request to either step of a join that passes sign-in
# and the forgery check counts, whatever its answer, in one count both controllers share under one scope. Those checks run
# first, then this, so a refused request reads nothing of the code. The counts are kept where the sign-in limit's are and
# reset the same way.
module JoinAttemptLimit
  extend ActiveSupport::Concern
  include ShowsHousehold

  # Attempts one signed-in user gets within the window.
  USER_LIMIT = 10
  # Attempts one client address gets, whoever makes them: room for a family behind one router, not for guessing.
  ADDRESS_LIMIT = 30
  # The window both counts are of. With the limits, about 100,000 guesses from one address in a code's 7 days.
  WINDOW = 3.minutes

  included do
    store = Rails.application.config.x.sign_in_rate_limit_store || Rails.cache
    # The address first: a request past its limit then adds nothing to the user's count.
    rate_limit to: ADDRESS_LIMIT, within: WINDOW, only: :create, scope: "household_join", name: "address",
      by: -> { request.remote_ip }, with: -> { refuse_join_attempt }, store: store
    rate_limit to: USER_LIMIT, within: WINDOW, only: :create, scope: "household_join", name: "user",
      by: -> { Current.user.id }, with: -> { refuse_join_attempt }, store: store
  end

  private
    def refuse_join_attempt
      flash.now[:alert] = "Too many attempts. Try again in a few minutes."
      render_household_page(status: :too_many_requests)
    end
end

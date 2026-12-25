# The household page (spec 120 decision 11), for its own controller and for the join's two steps, which answer a refusal
# with the page. Everything is read through the signed-in user; no request names a household.
module ShowsHousehold
  extend ActiveSupport::Concern

  private
    # Reads what the page shows: a fixed number of queries, however many members. The live invitation is read only for a
    # manager, so a plain member's page never holds the code (decision 6). Who is shown the Leave section is
    # `Household::Leaving`'s to say, so the page offers what the write would do (spec 122 decision 6).
    def load_household_page
      @membership = Current.user.membership
      @household = @membership.household
      @memberships = @household.memberships.includes(:user).order(:created_at, :id).to_a
      @alone = @memberships.one?
      @can_join = Household::Joining.open_to?(Current.user)
      @may_leave = Household::Leaving.new(user: Current.user).check == :ready
      @invitation = Household::Invitation.live.find_by(household: @household) if @membership.manager?
    end

    # Renders the household page, not to be stored: it shows a code that can be withdrawn or used (decision 5). Turbo is
    # asked not to keep a snapshot by the page itself.
    #
    # @param status [Symbol] the response's status
    # @param code_error [String, nil] what to say under the code field
    # @param code [String, nil] what the code field holds, so a refused code can be corrected
    def render_household_page(status: :ok, code_error: nil, code: nil)
      no_store
      load_household_page
      @code_error = code_error
      @code = code
      render "households/show", status:
    end
end

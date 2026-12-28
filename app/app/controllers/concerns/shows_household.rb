# The household page (spec 120 decision 11), for its own controller and for the join's two steps, which answer a refusal
# with the page. Everything is read through the signed-in user; no request names a household.
module ShowsHousehold
  extend ActiveSupport::Concern

  private
    # Reads what the page shows: a fixed number of queries, however many members or cards. The live invitation is read only
    # for a manager, so a plain member's page never holds the code (decision 6). The manager of a full household is shown
    # its plan in place of the create button (spec 174 decision 12), judged on the members already read. A household is named, with its members and
    # what its collection holds, once it has two or more members or households show (spec 123 decision 10). Who is shown
    # the Leave section is `Household::Leaving`'s to say: everyone but a person alone, the only manager included, whose
    # link leads to the refusal that says what to do first (spec 130 decision 6).
    def load_household_page
      @membership = Current.user.membership
      @household = @membership.household
      @memberships = @household.memberships.includes(:user).order(:created_at, :id).to_a
      @named = !@memberships.one? || Current.households_show?
      @shared_copies = @household.shared_account&.copies_count if @named
      @can_join = Household::Joining.open_to?(Current.user)
      @leave_section = Household::Leaving.new(user: Current.user).check != :alone
      @invitation = Household::Invitation.live.find_by(household: @household) if @membership.manager?
      @full_plan = @household.plan if @membership.manager? && @household.full?(@memberships.size)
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

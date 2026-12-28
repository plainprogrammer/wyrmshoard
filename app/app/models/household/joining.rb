class Household
  # Joining another household with its invitation code (spec 120 decisions 7 to 10): the one write that moves a person and
  # their account there. The membership is replaced by `Household#admit!`, which a departure (`Household::Leaving`) uses
  # too. Both of a join's steps ask here, `check` before the confirmation and `join!` on its button, so they refuse alike
  # and in one order: whether the person is alone, and whether their household collection would be thrown away, which say
  # nothing about the code, then the code, then whose it is, then whether that household has room (spec 174 decision 11).
  #
  # @see file:tenancy-and-accounts.md
  class Joining
    # Whether this person may join another household: only when theirs holds no one else (spec 120 decision 8; the maintainer's ruling of 2026-12-24). The one home of that rule: `check`, `join!` and the household page ask it. One
    # query, read from the database and never from the user's `membership` association.
    #
    # @param user [User]
    # @return [Boolean]
    def self.open_to?(user)
      !Membership.where(household_id: Membership.where(user_id: user.id).select(:household_id)).where.not(user_id: user.id).exists?
    end

    # The inviting household, once `check` answered `:ready` or `join!` answered `:joined`.
    #
    # @return [Household, nil]
    attr_reader :household

    # What the joiner's household collection holds (`Account#holdings`), once `check` or `join!` answered `:not_empty`:
    # counted by the same reads as the refusal, inside the write when `join!` refused.
    #
    # @return [Hash{Symbol => Integer}, nil]
    attr_reader :holdings

    # @param user [User] the joiner, who must be signed in as themselves: no request names one
    # @param code [String, nil] what was entered
    def initialize(user:, code:)
      @user = user
      @code = code
    end

    # What joining would answer now. Writes nothing.
    #
    # @return [Symbol] `:ready`, or `:not_alone`, `:not_empty`, `:invalid`, `:own_household` or `:full`
    def check
      found = look_up
      return found if found.is_a?(Symbol)

      @household = found.household
      :ready
    end

    # Joins, in one transaction (IMMEDIATE on SQLite, so writes are serialized) that reads its own preconditions: of two
    # joins with one code one succeeds, a household can't gain a member past its plan's limit, and it can't gain a member,
    # or its collection a card, between the check and the move. The reads pass the query cache, which a request has on and
    # which would answer a repeated read from before another process's commit.
    #
    # The joiner's account changes its `household_id` and `updated_at` only; the `users` row and their own collection are
    # not written (spec 120 decision 9). Beside that, the inviting household gets a household collection when it has none,
    # the joiner's old household's empty one goes with that household, and the joiner's sessions leave any household
    # collection they had chosen (spec 123 decisions 1, 2 and 11). The user's `membership` association is reset, and so is
    # what the current request had read of the joiner's working collection.
    #
    # @return [Symbol] `:joined`, or `:not_alone`, `:not_empty`, `:invalid`, `:own_household` or `:full` with nothing
    #   written; a refused code still works (spec 174 decision 11)
    # @raise [ActiveRecord::ActiveRecordError] when a step fails, with everything rolled back
    def join!
      @household = nil
      inviting = nil
      outcome = ActiveRecord::Base.uncached do
        ActiveRecord::Base.transaction do
          found = look_up
          next found if found.is_a?(Symbol)

          inviting = found.household
          move(found)
          :joined
        end
      end
      @household = inviting
      outcome
    ensure
      @user.association(:membership).reset
      read_the_session_again
    end

    private
      # The answer that refuses, or else the live invitation.
      def look_up
        return :not_alone unless self.class.open_to?(@user)
        return :not_empty if household_collection_holds_something?

        invitation = Household::Invitation.find_live(@code)
        return :invalid unless invitation

        return :own_household if Membership.exists?(user_id: @user.id, household_id: invitation.household_id)

        invitation.household.full? ? :full : invitation
      end

      # A household collection that holds something is never thrown away (spec 123 decision 11), so this comes before the
      # code is read. It also notes what is held, for the page that refuses.
      def household_collection_holds_something?
        collection = @user.household_collection
        return false unless collection&.holds_something?

        @holdings = collection.holdings
        true
      end

      def move(invitation)
        old = invitation.household.admit!(@user, role: :member)
        # Empty, as `look_up` read inside this write. Through the model, which releases a stored upload's file.
        old.shared_account&.destroy!
        old.destroy! # raises, so everything rolls back, if anything is still in it; its own code goes with it
        # Nothing of theirs from an earlier stay comes back with a rejoin (spec 123 decision 9).
        @user.discard_working_state_in(invitation.household.ensure_shared_account!)
        # The making above resets every member's sessions; a collection that was there already needs the joiner's reset.
        Session.where(user_id: @user.id).update_all(shared_collection: false)
        invitation.destroy! # a code works once (spec 120 decision 3)
      end

      # A request that joins goes on with its session, whose choice and working collection were read before the write.
      def read_the_session_again
        return unless Current.session&.user_id == @user.id

        Current.session.reload
        Current.reset_collection
      end
  end
end

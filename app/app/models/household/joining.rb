class Household
  # Joining another household with its invitation code (spec 120 decisions 7 to 10): the one write that moves a person and
  # their account there, and the one place a membership is replaced. Leaving (#382) is to reuse it. Both of a join's steps ask
  # here, `check` before the confirmation and `join!` on its button, so they refuse alike and in one order: whether the
  # person is alone, which says nothing about the code, then the code, then whose it is.
  #
  # @see file:tenancy-and-accounts.md
  class Joining
    # Whether this person may join another household: only when theirs holds no one else (spec 120 decision 8, pending
    # ruling P4, which changes only this). The one home of that rule: `check`, `join!` and the household page ask it. One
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

    # @param user [User] the joiner, who must be signed in as themselves: no request names one
    # @param code [String, nil] what was entered
    def initialize(user:, code:)
      @user = user
      @code = code
    end

    # What joining would answer now. Writes nothing.
    #
    # @return [Symbol] `:ready`, or `:not_alone`, `:invalid` or `:own_household`
    def check
      found = look_up
      return found if found.is_a?(Symbol)

      @household = found.household
      :ready
    end

    # Joins, in one transaction (IMMEDIATE on SQLite, so writes are serialized) that reads its own preconditions: of two
    # joins with one code one succeeds, and a household can't gain a member between the check and the move. The reads pass
    # the query cache, which a request has on and which would answer a repeated read from before another process's commit.
    # The account's `household_id` and `updated_at` are the only columns of a remaining row that change; the `users` row
    # and the collection are not written (spec 120 decision 9). The user's `membership` association is reset.
    #
    # @return [Symbol] `:joined`, or `:not_alone`, `:invalid` or `:own_household` with nothing written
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
    end

    private
      # The answer that refuses, or else the live invitation.
      def look_up
        return :not_alone unless self.class.open_to?(@user)

        invitation = Household::Invitation.find_live(@code)
        return :invalid unless invitation

        Membership.exists?(user_id: @user.id, household_id: invitation.household_id) ? :own_household : invitation
      end

      def move(invitation)
        membership = Membership.find_by!(user_id: @user.id)
        old = membership.household
        membership.delete # without callbacks: a membership refuses to be destroyed on its own
        Membership.create!(household: invitation.household, user: @user, role: :member)
        @user.account.reload.update!(household: invitation.household)
        old.destroy! # raises, so everything rolls back, if anything is still in it; its own code goes with it
        invitation.destroy! # a code works once (spec 120 decision 3, pending ruling P3)
      end
  end
end

class Household
  # A person's departure from a household, leaving it or removed by a manager (spec 122 decisions 1 to 4 and 8): one object
  # for both, so that what a departure does is written once. A departure moves the person and their account into a new
  # household of one, and the old household keeps its name, its other members, its code and its household collection; the
  # departed person's working state in that collection goes (spec 123 decisions 9 and 15).
  #
  # The writes read their own preconditions, in one transaction (IMMEDIATE on SQLite, so writes are serialized) and past the
  # query cache, which a request has on and which would answer a repeated read from before another process's commit: of two
  # managers who leave at once one is refused, and a person who has gone already is not moved twice.
  #
  # No request names a household or a membership: everything is found from the signed-in user, and a member is a user's id
  # looked up among the members of that user's own household.
  #
  # @see file:tenancy-and-accounts.md
  class Leaving
    # The name of the household a page or a line is about: the actor's, set by {#check} when it answers `:ready` or
    # `:only_manager`, by {#removable} and by a departure that was made.
    #
    # @return [String, nil]
    attr_reader :household_name

    # @param user [User] the person acting, who must be signed in as themselves: no request names one
    def initialize(user:)
      @user = user
    end

    # What leaving would answer now. Writes nothing.
    #
    # @return [Symbol] `:ready`, or `:alone` (a household of one has nothing to leave) or `:only_manager` (spec 122 ruling P2)
    def check
      @household_name = nil
      membership = Membership.find_by!(user_id: @user.id)
      # Asked here, and not of `Household::Joining.open_to?`: who may join is a rule of its own, which can tighten (spec 122 O3)
      # without a household of one gaining anything to leave.
      return :alone unless Membership.where(household_id: membership.household_id).where.not(id: membership.id).exists?

      @household_name = membership.household.name
      membership.last_manager? ? :only_manager : :ready
    end

    # Leaves, in one transaction. The leaver's account's `household_id` and `updated_at` are the only columns of a remaining
    # row that change: the `users` row and their own collection are not written (spec 122 decision 1). Their number-entry
    # list, scanner sitting and stored upload in the household collection are removed, the file when the write commits
    # (spec 123 decision 9). The user's `membership` association is reset, and so is what the current request had read of
    # their working collection. A second call finds the person alone.
    #
    # @return [Symbol] `:left`, or `:alone` or `:only_manager` with nothing written
    # @raise [ActiveRecord::ActiveRecordError] when a step fails, with everything rolled back
    def leave!
      write do
        answer = check
        next answer unless answer == :ready

        part(@user)
        :left
      end
    ensure
      @user.association(:membership).reset
      # A request that leaves goes on with its session, whose working collection was read before the write.
      Current.reset_collection if Current.session&.user_id == @user.id
    end

    # The membership of the member a manager is about to remove. Writes nothing.
    #
    # @param member_id [String, Integer] the member's user id, digits only
    # @return [Membership]
    # @raise [ActiveRecord::RecordNotFound] when the id is not that of a member of the actor's household whom the actor
    #   may remove (see {Membership#may_remove?}), whatever the reason
    def removable(member_id)
      @household_name = nil
      raise ActiveRecord::RecordNotFound unless member_id.to_s.match?(/\A\d+\z/)

      actor = Membership.find_by!(user_id: @user.id)
      member = Membership.find_by!(user_id: member_id, household_id: actor.household_id)
      raise ActiveRecord::RecordNotFound unless actor.may_remove?(member)

      @household_name = actor.household.name
      member
    end

    # Removes a member, in one transaction that asks {#removable} again, so an actor demoted or a member gone since the page
    # was drawn is refused. The member keeps their collection and stays signed in; their `users` row gets the name of the
    # household they were removed from, which they are told once (spec 122 decision 7). Their working state in the household
    # collection is removed, as {#leave!} removes a leaver's. Their sessions are not written.
    #
    # @param member_id [String, Integer] the member's user id, digits only
    # @return [User] the removed user
    # @raise [ActiveRecord::RecordNotFound] as {#removable}, with nothing written
    # @raise [ActiveRecord::ActiveRecordError] when a step fails, with everything rolled back
    def remove!(member_id)
      removed = nil
      write do
        removed = removable(member_id).user
        part(removed)
        removed.update!(removed_from_household: @household_name)
        removed
      end
    ensure
      removed&.association(:membership)&.reset
    end

    private
      # One write that reads the database, never the query cache.
      def write(&) = ActiveRecord::Base.uncached { ActiveRecord::Base.transaction(&) }

      # Moves +user+ and their account into a new household of one, as its manager. The caller holds the transaction.
      def part(user)
        old = Membership.find_by!(user_id: user.id).household
        leave_household_collection(user:, household: old)
        household = Household.of_one(user.name)
        household.save!
        household.admit!(user, role: :manager)
      end

      # What a departure does about the household collection, called inside every departure's write before the membership
      # moves, and the one place for it (spec 122 O1 to O3, spec 123 decisions 9 and 15). The departed person's reach ends
      # with the membership: each of their sessions resolves its working collection from it on its next request, so none is
      # written here, and what a session holds of the household collection is found only through both. The copies they
      # borrowed stay marked as theirs, cut from them and their deck (spec 142 decision 9). What goes is their working state
      # there, through its models, so that a stored file goes too; the departure's transaction holds it, and the file is
      # released only when that commits. The collection stays: someone remains.
      def leave_household_collection(user:, household:)
        collection = household.shared_account
        return unless collection

        Loan.unlink!(household: collection, user:)
        user.discard_working_state_in(collection)
      end
  end
end

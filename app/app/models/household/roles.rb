class Household
  # A role change in a household (spec 130): a manager makes a member a manager, or stops being one. These are the only
  # two role changes there are, and each writes that one membership's `role` and `updated_at` and nothing else
  # (decision 1). Who may make each is asked of {Membership#may_promote?} and {Membership#may_step_down?}.
  #
  # The writes read their own preconditions, in one transaction (IMMEDIATE on SQLite, so writes are serialized) and past the
  # query cache, which a request has on and which would answer a repeated read from before another process's commit: of two
  # managers who step down at once one is refused, and an actor demoted since the request read them promotes no one
  # (decision 8).
  #
  # No request names a role, a household or a membership: everything is found from the signed-in user, and a member is a
  # user's id looked up among the members of that user's own household.
  #
  # @see file:tenancy-and-accounts.md
  class Roles
    # @param user [User] the person acting, who must be signed in as themselves: no request names one
    def initialize(user:) = @user = user

    # The membership of the member the actor is about to make a manager. Writes nothing.
    #
    # @param member_id [String, Integer] the member's user id, digits only
    # @return [Membership, nil] nil when the id names another manager of the actor's household, who is what was asked for
    #   already: a second send, or two managers who promote one person at once (spec 130 decision 2)
    # @raise [ActiveRecord::RecordNotFound] for everything else the actor may not promote, whatever the reason: the actor
    #   is not a manager, or the id is their own, another household's, nobody's or not a number
    def promotable(member_id)
      raise ActiveRecord::RecordNotFound unless member_id.to_s.match?(/\A\d+\z/)

      actor = Membership.find_by!(user_id: @user.id)
      # Asked before the member is looked up, so that no answer tells a plain member who is a manager.
      raise ActiveRecord::RecordNotFound unless actor.manager?

      member = Membership.find_by!(user_id: member_id, household_id: actor.household_id)
      return member if actor.may_promote?(member)
      raise ActiveRecord::RecordNotFound if member.id == actor.id

      nil
    end

    # Makes a member a manager, in one transaction that asks {#promotable} again, so an actor demoted or a member gone since
    # the page was drawn is refused. Safe to call twice: the second writes nothing. Resets the actor's `membership`
    # association.
    #
    # @param member_id [String, Integer] the member's user id, digits only
    # @return [User, nil] the promoted user, or nil with nothing written when they are another manager already
    # @raise [ActiveRecord::RecordNotFound] as {#promotable}, with nothing written
    # @raise [ActiveRecord::ActiveRecordError] when the write fails, with nothing changed
    def promote!(member_id)
      write do
        member = promotable(member_id)
        next unless member

        member.update!(role: "manager")
        member.user
      end
    end

    # What stepping down would answer now. Writes nothing.
    #
    # @return [Symbol] `:ready`; `:only_manager`, the only manager of a household with others; or `:nothing`, where there is
    #   no role to give up: a plain member, or a household of one (spec 130 decision 7)
    def check_step_down
      actor = Membership.find_by!(user_id: @user.id)
      memberships = Membership.where(household_id: actor.household_id).to_a
      return :ready if actor.may_step_down?(memberships)

      actor.manager? && memberships.many? ? :only_manager : :nothing
    end

    # Stops the actor being a manager, in one transaction that asks {#check_step_down} again. Resets the actor's
    # `membership` association. A second call finds a plain member.
    #
    # @return [Symbol] `:stepped_down`, or `:only_manager` or `:nothing` with nothing written
    # @raise [ActiveRecord::ActiveRecordError] when the write fails, with nothing changed
    def step_down!
      write do
        answer = check_step_down
        next answer unless answer == :ready

        Membership.find_by!(user_id: @user.id).update!(role: "member")
        :stepped_down
      end
    end

    private
      # One write that reads the database, never the query cache.
      def write(&)
        ActiveRecord::Base.uncached { ActiveRecord::Base.transaction(&) }
      ensure
        @user.association(:membership).reset
      end
  end
end

class Household
  # The printing limit of a limited household, asked inside the write it judges (spec 174 FR-1). It judges on a live count,
  # never on the stored one (decision 5).
  #
  # @see file:tenancy-and-accounts.md
  class EntryLimit
    # A refused addition. +count+ is the figure the refusal names: what is held now for an add, what would be held
    # afterwards for an import or an Undo. Not an `ActiveRecord::RecordInvalid`, which callers answer as the lot cap.
    class Reached < StandardError
      attr_reader :count, :limits, :plan_name

      # @api private
      def initialize(count:, limits:, plan_name:)
        @count, @limits, @plan_name = count, limits, plan_name
        super("over the plan's limit at #{count}")
      end
    end

    # The limit of the household +account+ is in now. The household is found by the account's id, past the query cache,
    # never from `account.household_id`: that was loaded with the session and can predate a join or a departure. One
    # query, none with hosted mode off.
    #
    # @param account [Account]
    # @return [EntryLimit, nil] nil with hosted mode off (loading nothing), for a household with no printing limit and
    #   when no household is found
    def self.for(account)
      return unless Hosted.on?

      household = ActiveRecord::Base.uncached { Household.joins(:accounts).find_by(accounts: { id: account.id }) }
      new(household) if household&.limits&.ceiling
    end

    # @api private
    def initialize(household)
      @household = household
    end

    # Admits one add of a printing, or refuses it. Call it inside the transaction of the write it judges, which holds the
    # write lock: a count read before it could be passed by another add. A held printing is always admitted. One query, two
    # for a printing not held; it writes nothing.
    #
    # @param entry [Catalog::Entry]
    # @return [nil]
    # @raise [Reached] when the household does not hold +entry+ and holds at least its plan's ceiling, with that count
    def admit!(entry)
      return if Household::EntryCount.holds?(@household.id, entry.id)

      count = Household::EntryCount.live(@household.id)
      raise reached(count) if count >= @household.limits.ceiling
    end

    # Judges an import into one account of the household, all or nothing (spec 174 decision 8): refused only when it adds a
    # printing the household does not hold now and the household would hold more printings afterwards than the ceiling. A
    # printing a lot it does not remove still holds, in any account, stays counted. Call it inside the write it judges, as
    # {#admit!}; a preview calls it outside one, to say what an apply would answer. One query, none when +adding+ is empty;
    # it reads every lot's two ids, and writes nothing.
    #
    # @param removing [Array<Integer>] the ids of the lots the import would remove
    # @param adding [Array<Integer>] the catalog entry ids of the lots it would add, repeats allowed
    # @return [Reached, nil] with the count the household would hold; nil when the import may be applied
    def refused_import(removing:, adding:)
      return if adding.empty?

      held = ActiveRecord::Base.uncached { Household::EntryCount.lots_of(@household.id).pluck(:id, :catalog_entry_id) }
      return if (adding.to_set - held.map(&:last)).empty?

      removing = removing.to_set
      after = held.filter_map { |id, entry_id| entry_id unless removing.include?(id) }.to_set.merge(adding).size
      reached(after) if after > @household.limits.ceiling
    end

    # Judges the Undo of a bulk removal, which is not an addition (spec 174 decision 9): refused only when what it restores
    # would leave the household with more printings than both twice the ceiling and what it held just before that removal,
    # so a household within its limit always gets its cards back. Call it inside the write it judges, as {#admit!}. One
    # query, none without +before+; it writes nothing.
    #
    # @param adding [Array<Integer>] the catalog entry ids of the lots the Undo would put back, repeats allowed
    # @param before [Integer, nil] the household's count just before the removal; nil was not recorded and guards nothing
    # @return [Reached, nil] with the count the household would hold; nil when the Undo may restore
    def refused_undo(adding:, before:)
      return unless before

      held = ActiveRecord::Base.uncached { Household::EntryCount.lots_of(@household.id).distinct.pluck(:catalog_entry_id) }
      after = held.to_set.merge(adding).size
      reached(after) if after > [ @household.limits.ceiling * 2, before ].max
    end

    private
      def reached(count) = Reached.new(count:, limits: @household.limits, plan_name: @household.plan.name)
  end
end

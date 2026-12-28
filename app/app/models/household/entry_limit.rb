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

    # Judges an import.
    #
    # @return [Reached, nil]
    def refused_import(removing:, adding:) = raise(NotImplementedError)

    # Judges the Undo of a bulk removal.
    #
    # @return [Reached, nil]
    def refused_undo(adding:, before:) = raise(NotImplementedError)

    private
      def reached(count) = Reached.new(count:, limits: @household.limits, plan_name: @household.plan.name)
  end
end

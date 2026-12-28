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

    # The limit of the household +account+ is in.
    #
    # @param account [Account]
    # @return [EntryLimit, nil] nil with hosted mode off (loading nothing) and for a household with no printing limit
    def self.for(account)
      raise NotImplementedError
    end

    # Refuses a new printing at the ceiling.
    #
    # @param entry [Catalog::Entry]
    # @return [nil]
    def admit!(entry) = raise(NotImplementedError)

    # Judges an import.
    #
    # @return [Reached, nil]
    def refused_import(removing:, adding:) = raise(NotImplementedError)

    # Judges the Undo of a bulk removal.
    #
    # @return [Reached, nil]
    def refused_undo(adding:, before:) = raise(NotImplementedError)
  end
end

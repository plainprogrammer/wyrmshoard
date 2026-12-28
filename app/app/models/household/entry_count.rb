class Household
  # How many different printings a household holds across all its accounts, quantities, wishes and proxies not counted
  # (spec 174 Terms), and the copy of that figure kept for showing (`households.entry_count`, decision 6). The counts here
  # cross the household's accounts, on purpose (spec 174 decision 15): they give a count and a yes or no, nothing of a lot.
  #
  # The stored copy judges nothing. It is written only by `update_all` with SQL strings, so a household's `updated_at` is
  # never touched for it (FR-3).
  #
  # @see file:tenancy-and-accounts.md
  module EntryCount
    # What a page shows of a limited household: its stored count and the limits and name of its plan.
    Standing = Data.define(:count, :limits, :plan_name)

    # The count of the household in the row it is read with or written to. Correlated to `households`, so that a count and
    # its store are one statement and no count read earlier is ever written.
    COUNT_SQL = "(SELECT COUNT(DISTINCT lots.catalog_entry_id) FROM lots INNER JOIN accounts ON accounts.id = lots.account_id " \
                "WHERE accounts.household_id = households.id)".freeze
    # The assignment that counts and stores.
    STORE = "entry_count = #{COUNT_SQL}".freeze
    # The assignment that forgets the stored count.
    FORGET = "entry_count = NULL".freeze
    # The live count, only for a household on one of the plan keys bound to it, so that no other plan's lots are read.
    LIMITED_COUNT_SQL = "CASE WHEN households.plan_key IN (?) THEN #{COUNT_SQL} END".freeze

    # The lots of every account of a household.
    #
    # @param household_id [Integer, ActiveRecord::Relation] the id, or a relation that selects it, read in the same statement
    # @return [ActiveRecord::Relation<Lot>]
    def self.lots_of(household_id) = Lot.where(account_id: Account.where(household_id:).select(:id))

    # The count now, past the query cache. One query.
    #
    # @param household_id [Integer, ActiveRecord::Relation] as {.lots_of} takes it
    # @return [Integer]
    def self.live(household_id) = ActiveRecord::Base.uncached { lots_of(household_id).distinct.count(:catalog_entry_id) }

    # Whether the household holds the printing now, past the query cache. One query.
    #
    # @param household_id [Integer]
    # @param catalog_entry_id [Integer]
    # @return [Boolean]
    def self.holds?(household_id, catalog_entry_id) = ActiveRecord::Base.uncached { lots_of(household_id).exists?(catalog_entry_id:) }

    # What a page shows of a limited household (spec 174 decision 6). Ask `Hosted.on?` before calling it. One query; when
    # nothing is stored, one more that counts and stores only if there is still nothing stored, and one that reads what is
    # then stored, so a removal committed meanwhile is never overwritten. A busy database is logged and the live count
    # shown, unstored.
    #
    # @param household_id [Integer]
    # @return [Standing, nil] nil for a plan without a printing limit and for a household that is gone
    def self.standing(household_id)
      ActiveRecord::Base.uncached do
        plan_key, count = Household.where(id: household_id).pick(:plan_key, :entry_count)
        plan = Household::Plan.find(plan_key)
        next unless plan&.limits&.entries

        count ||= count_and_store(household_id)
        Standing.new(count:, limits: plan.limits, plan_name: plan.name) if count
      end
    end

    # Brings the stored count up to date after a write (spec 174 decision 6): stored for a limited household when it
    # differs, forgotten for any other. Ask `Hosted.on?` before calling it. One read, and at most one write. A database
    # error is logged and swallowed, so that a write already committed is never answered as a failure.
    #
    # @param household_id [Integer, ActiveRecord::Relation] as {.lots_of} takes it
    # @return [void]
    def self.refresh!(household_id)
      limited = Household::Plan::ALL.select { it.limits.entries }.map(&:key)
      plan_key, stored, count = ActiveRecord::Base.uncached do
        Household.where(id: household_id).pick(:plan_key, :entry_count, Arel.sql(LIMITED_COUNT_SQL, limited))
      end
      if limited.include?(plan_key)
        write(Household.where(id: household_id), STORE) unless stored == count
      elsif stored
        write(Household.where(id: household_id), FORGET)
      end
    rescue ActiveRecord::ActiveRecordError, SQLite3::BusyException => error
      Rails.logger.warn "household entry count not refreshed: #{error.class}"
    end

    # Forgets the stored count of households that gained or lost an account or a user (spec 174 decision 6), so that the
    # next reader counts again. At most one write, none with hosted mode off. Safe inside a transaction; a busy database is
    # logged and the write skipped.
    #
    # @param household_ids [Array<Integer>]
    # @return [void]
    def self.forget!(*household_ids)
      return unless Hosted.on?

      write(Household.where(id: household_ids).where.not(entry_count: nil), FORGET)
    rescue ActiveRecord::StatementTimeout, SQLite3::BusyException => error
      Rails.logger.warn "household entry count not forgotten: #{error.class}"
    end

    # Counts one household and stores the figure, in one statement, whatever its plan and the mode.
    #
    # @param household_id [Integer]
    # @return [void]
    # @raise [ActiveRecord::ActiveRecordError] when the write fails
    def self.recount!(household_id)
      write(Household.where(id: household_id), STORE)
    end

    # Recounts every household, one at a time, each in its own short write: what `households:recount` runs.
    #
    # @return [Integer] how many households
    # @raise [ActiveRecord::ActiveRecordError] when a write fails; those before it are recounted
    def self.recount_all! = Household.ids.each { recount!(it) }.size

    def self.count_and_store(household_id)
      write(Household.where(id: household_id, entry_count: nil), STORE)
      Household.where(id: household_id).pick(:entry_count)
    rescue ActiveRecord::StatementTimeout, SQLite3::BusyException => error
      Rails.logger.warn "household entry count not stored: #{error.class}"
      live(household_id)
    end

    # Every write of the stored count.
    def self.write(households, assignment) = households.update_all(assignment)
    private_class_method :count_and_store, :write
  end
end

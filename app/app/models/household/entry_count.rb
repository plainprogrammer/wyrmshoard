class Household
  # How many different printings a household holds across all its accounts, quantities, wishes and proxies not counted
  # (spec 174 Terms), and the copy of that figure kept for showing (`households.entry_count`, decision 6). Both reads here
  # cross the household's accounts, on purpose (spec 174 decision 15): they give a count and a yes or no, nothing of a lot.
  module EntryCount
    # The lots of every account of a household.
    #
    # @param household_id [Integer]
    # @return [ActiveRecord::Relation<Lot>]
    def self.lots_of(household_id) = Lot.where(account_id: Account.where(household_id:).select(:id))

    # The count now, past the query cache. One query.
    #
    # @param household_id [Integer]
    # @return [Integer]
    def self.live(household_id) = ActiveRecord::Base.uncached { lots_of(household_id).distinct.count(:catalog_entry_id) }

    # Whether the household holds the printing now, past the query cache. One query.
    #
    # @param household_id [Integer]
    # @param catalog_entry_id [Integer]
    # @return [Boolean]
    def self.holds?(household_id, catalog_entry_id) = ActiveRecord::Base.uncached { lots_of(household_id).exists?(catalog_entry_id:) }
  end
end

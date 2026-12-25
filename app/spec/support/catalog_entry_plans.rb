# Puts the indexes of `catalog_entries` in the order each kind of instance has them, and reads the plan of every lookup by
# card a block runs. Without `ANALYZE`, which no instance runs, SQLite chooses between indexes it rates alike by the order
# they were created in, so a plan example holds only for the order it ran in (spec 137).
#
# The reordering is DDL inside the example's transaction, which rolls back with it. Don't use it in an example that commits.
module CatalogEntryPlans
  # A fresh install, which loads `db/schema.rb`, and an upgraded one, where a migration created the card's index last.
  ORDERS = %i[fresh upgraded].freeze

  # A condition on the card, as Active Record writes one: what makes a statement a lookup by card.
  BY_CARD = /"catalog_entries"\."catalog_identity_id" (=|IN )/

  # The `catalog_entries` line of a plan that reads by the card (spec 137).
  READS_BY_CARD = /\ASEARCH catalog_entries USING (COVERING )?INDEX index_catalog_entries_on_identity_retired_kind_type \(catalog_identity_id=\?/

  # Drops and creates again every index of `catalog_entries`, from their own definitions, in the order asked for.
  #
  # @param order [Symbol] one of {ORDERS}: `:fresh`, the order `db/schema.rb` creates them in, or `:upgraded`, the same with
  #   the index that leads with the card created last
  # @return [void]
  # @raise [RuntimeError] when the database's indexes aren't the ones `db/schema.rb` lists
  def order_catalog_entry_indexes(order)
    definitions = plan_connection.select_rows(
      "SELECT name, sql FROM sqlite_master WHERE type = 'index' AND tbl_name = 'catalog_entries' AND sql IS NOT NULL"
    ).to_h
    names = Rails.root.join("db/schema.rb").read[/create_table "catalog_entries".*?^  end/m].scan(/t\.index .*name: "([^"]+)"/).flatten
    raise "catalog_entries has other indexes than db/schema.rb: #{definitions.keys}" unless names.sort == definitions.keys.sort

    by_card = plan_connection.indexes("catalog_entries").find { it.columns.first == "catalog_identity_id" }.name
    names = names.without(by_card) + [ by_card ] if order == :upgraded

    definitions.each_key { plan_connection.execute("DROP INDEX #{it}") }
    names.each { plan_connection.execute(definitions.fetch(it)) }
  end

  # The plan of each distinct statement the block runs that names a card, as that plan's lines on `catalog_entries`. A
  # statement run twice counts once, so the count doesn't depend on the query cache; cached ones are left out.
  #
  # @return [Array<String>] one string a statement, in the order they first ran
  def card_lookup_plans
    statements = []
    callback = ->(*, payload) { statements << [ payload[:sql], payload[:binds] ] if !payload[:cached] && payload[:sql].match?(BY_CARD) }
    ActiveRecord::Base.uncached { ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { yield } }

    statements.uniq(&:first).map do |sql, binds|
      lines = plan_connection.select_rows("EXPLAIN QUERY PLAN #{sql}", "plan", binds).map(&:last)
      lines.grep(/\A(SEARCH|SCAN) catalog_entries\b/).join(" ; ")
    end
  end

  private
    def plan_connection = Catalog::Entry.lease_connection
end

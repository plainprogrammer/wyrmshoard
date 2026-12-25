# Adds borrowing (spec 142, ADR 0039): a location of kind "loan" holds borrowed copies, and a `loans` row of it says who has
# them and in which deck zone. The kind and the name-length checks are widened under new names, so each step can tell
# whether it has run.
class AddLoans < ActiveRecord::Migration[8.1]
  # SQLite copies a table to add or remove a check constraint, and `locations` is pointed at by restrict, cascade and nullify
  # keys. Rails turns enforcement off for a copy only outside a transaction (as for AddDecks), so this migration runs
  # without one and every step is guarded: a run that stopped part way is finished by the next boot.
  disable_ddl_transaction!

  KIND = "locations_kind_known_with_loan".freeze
  NAME_LENGTH = "locations_name_length_by_kind".freeze
  OLD_KIND = "locations_kind_known".freeze
  OLD_NAME_LENGTH = "locations_name_length".freeze

  def up
    # Both new checks before either old one goes, so no row is ever unguarded.
    add_check KIND, "kind IN ('place', 'deck', 'deck_zone', 'loan')"
    add_check NAME_LENGTH, "length(name) BETWEEN 1 AND CASE WHEN kind = 'loan' THEN 100 ELSE 60 END"
    remove_check OLD_KIND
    remove_check OLD_NAME_LENGTH
    create_table :loans, if_not_exists: true do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }
      t.references :location, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.references :borrower, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :zone, foreign_key: { to_table: :locations, on_delete: :nullify }
      t.references :from_location, foreign_key: { to_table: :locations, on_delete: :nullify }
      t.timestamps
    end
  end

  def down
    loans = table_exists?(:loans) ? select_value("SELECT COUNT(*) FROM loans").to_i : 0
    loans = [ loans, select_value("SELECT COUNT(*) FROM locations WHERE kind = 'loan'").to_i ].max
    if loans.positive?
      raise ActiveRecord::IrreversibleMigration,
            "#{loans} #{loans == 1 ? "loan exists" : "loans exist"}; mark the borrowed copies returned before rolling back"
    end

    drop_table :loans, if_exists: true
    add_check OLD_KIND, "kind IN ('place', 'deck', 'deck_zone')"
    add_check OLD_NAME_LENGTH, "length(name) BETWEEN 1 AND 60"
    remove_check KIND
    remove_check NAME_LENGTH
  end

  private
    def add_check(name, expression)
      add_check_constraint :locations, expression, name: name unless check_constraint_exists?(:locations, name: name)
    end

    def remove_check(name)
      remove_check_constraint :locations, name: name if check_constraint_exists?(:locations, name: name)
    end
end

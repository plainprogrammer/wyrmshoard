# Replaces the index on catalog_entries (catalog_identity_id) with one on (catalog_identity_id, retired_at, kind,
# collectible_type) (spec 137, #570). A lookup of a card's searchable printings names the card, `retired_at IS NULL` and the
# kind: with the card alone indexed, SQLite takes the index on (kind, retired_at), which matches almost every printing. The
# type is in it for the lookups that also name one: without it they take the index on the type on an upgraded instance. The
# new index leads with the card, so it serves what the old one did, the foreign key among them. Indexes only, reversible,
# safe to run unattended on boot.
class ReplaceCatalogEntriesIdentityIndex < ActiveRecord::Migration[8.1]
  def change
    add_index :catalog_entries, %i[catalog_identity_id retired_at kind collectible_type],
      name: "index_catalog_entries_on_identity_retired_kind_type"
    remove_index :catalog_entries, :catalog_identity_id, name: "index_catalog_entries_on_catalog_identity_id"
  end
end

# Adds an index on catalog_entries (catalog_set_id, number, language) for the market price reader's twin lookup (spec 101,
# Data Model): a non-English printing looks for the printing of the same set and collector number in the reference language,
# and the one index on catalog_set_id alone would filter every entry of each set a table page names. The lookup narrows by
# kind and retirement in Ruby, so the index adds no column and no uniqueness (two matches are possible in principle). The
# index on catalog_set_id stays: it is a prefix of this one now, and the migration only adds. A plain add_index, reversible,
# safe to run unattended on boot.
class AddSetNumberLanguageIndexToCatalogEntries < ActiveRecord::Migration[8.1]
  def change
    add_index :catalog_entries, %i[catalog_set_id number language], name: "index_catalog_entries_on_set_number_language"
  end
end

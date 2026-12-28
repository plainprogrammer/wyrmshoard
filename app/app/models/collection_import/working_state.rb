# Ends the lists of an account, every member's (spec 123 decision 9), that point at lots, which a replaced collection
# makes wrong (spec 028 decision 7): bulk removals and Got it can no longer be undone, bulk selections go, and the
# number-entry list, scanner sitting and build sittings are done. A replaced proxy ends the build sittings too, whose Undo
# counts proxies (spec 173 FR-4). An Undo of a Got it after the apply would take copies out of the number
# the file set (spec 117 decision 10). A replaced wish list ends only the lists that point at wishes: the number-entry list
# and Got it's Undo (spec 116 decision 9).
module CollectionImport::WorkingState
  # Ends every list that points at lots, those that also point at wishes among them.
  #
  # @param account [Account] whose lists to end
  # @return [void] writes to the database; safe to call twice, and meant to run inside the apply's transaction
  def self.clear!(account)
    clear_wish_lists!(account)
    clear_build_sittings!(account)
    account.scanner_sittings.find_each(&:destroy!)
    account.bulk_selections.destroy_all
    account.bulk_removals.undoable.find_each { |removal| removal.update!(lots_data: nil) }
  end

  # Ends every member's sitting in build mode: the one step an apply that writes a proxy and no lot takes, since such a
  # change makes no other list wrong (spec 068 AC-7.11).
  #
  # @param account [Account] whose sittings to end
  # @return [void] writes to the database; safe to call twice, and meant to run inside the apply's transaction
  def self.clear_build_sittings!(account)
    account.deck_build_sittings.destroy_all
  end

  # Ends the lists that point at wishes, the number-entry list and Got it's Undo: the one step an apply takes before it
  # removes or rewrites a wish, so that a later list of this kind is ended here too (spec 116 decision 9; spec 117 AC-3.13).
  #
  # @param account [Account] whose lists to end
  # @return [void] writes to the database; safe to call twice, and meant to run inside the apply's transaction
  def self.clear_wish_lists!(account)
    account.number_entries.find_each(&:destroy!)
    Wish::Acquisition.end_for!(account)
  end
end

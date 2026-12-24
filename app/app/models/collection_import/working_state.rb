# Ends the per-account lists that point at lots, which a replaced collection makes wrong (spec 028 decision 7): bulk
# removals can no longer be undone, bulk selections go, and the number-entry list and scanner sitting are done. A replaced
# wish list ends only the lists that point at wishes (spec 116 decision 9).
module CollectionImport::WorkingState
  # Ends every list that points at lots, those that also point at wishes among them.
  #
  # @param account [Account] whose lists to end
  # @return [void] writes to the database; safe to call twice, and meant to run inside the apply's transaction
  def self.clear!(account)
    clear_wish_lists!(account)
    account.scanner_sitting&.destroy!
    account.bulk_selections.destroy_all
    account.bulk_removals.undoable.find_each { |removal| removal.update!(lots_data: nil) }
  end

  # Ends the lists that point at wishes, today the number-entry list: the one step an apply takes before it removes or
  # rewrites a wish, so that a later list of this kind is ended here too (spec 116 decision 9).
  #
  # @param account [Account] whose lists to end
  # @return [void] writes to the database; safe to call twice, and meant to run inside the apply's transaction
  def self.clear_wish_lists!(account)
    account.number_entry&.destroy!
  end
end

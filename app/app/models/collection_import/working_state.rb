# Ends the per-account lists that point at lots, which a replaced collection makes wrong (spec 028 decision 7): bulk
# removals and Got it can no longer be undone, bulk selections go, and the number-entry list and scanner sitting are done.
# An Undo of a Got it after the apply would take copies out of the number the file set (spec 117 decision 10).
module CollectionImport::WorkingState
  # Ends those lists for one account. Writes; call it inside the apply's transaction, once a lot is written.
  #
  # @param account [Account]
  # @return [void]
  def self.clear!(account)
    account.number_entry&.destroy!
    account.scanner_sitting&.destroy!
    account.bulk_selections.destroy_all
    account.bulk_removals.undoable.find_each { |removal| removal.update!(lots_data: nil) }
    Wish::Acquisition.end_for!(account)
  end
end

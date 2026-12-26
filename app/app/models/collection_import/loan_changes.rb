# Writes the loans of the borrowed lots an apply adds to a household collection (spec 142 AC-7.3): for each borrower's name, as
# the file writes it, and source place, a loan location named for the borrower and a loan with no borrower and no zone, as a
# departure leaves one. A file names no user and no deck, so nothing links them again; a member marks the copies returned.
# Two spellings of one name stay two loans, so each lot reads as its file wrote it.
#
# A household collection is applied to only while nothing is borrowed (spec 142 decision 13), so every loan here is new. Two
# statements per BATCH_SIZE loans, whatever their number (spec 028 FR-4); the reader has judged the names, so the bulk
# statements skip the models' validations on purpose, as the lots' do, and a spec reads the written rows back.
# Collectible-agnostic.
# @see file:data-portability.md
module CollectionImport::LoanChanges
  # Writes one loan for each borrower and source among the lots to be written. Runs inside the apply's write transaction,
  # after the places are written; not safe to call twice, since it makes new loans each time.
  #
  # @param account [Account] the household collection
  # @param rows [Array<Hash>] the attributes of the lots the apply writes; a borrowed one's `:loan` is the pair of the
  #   borrower's name as written and the source place's comparison key, nil for no source
  # @param places [Hash{String => Integer}] the account's place ids by comparison key
  # @return [Hash{Array(String, String) => Integer}] the loan location's id by that pair; empty when no lot is borrowed
  # @raise [KeyError] for a source that is no place of the account
  def self.write!(account, rows, places)
    pairs = rows.filter_map { it[:loan] }.uniq
    pairs.zip(pairs.each_slice(CollectionImport::BATCH_SIZE).flat_map { write_slice!(account, it, places) }).to_h
  end

  # The loan location ids of +pairs+, in their order.
  def self.write_slice!(account, pairs, places)
    now = Time.current
    locations = pairs.map do |borrowed_by, _from_key|
      named = Location.new(loan_name: borrowed_by) # for the name and the unique comparison key a loan's location has
      { account_id: account.id, kind: "loan", name: named.name, name_key: named.name_key, created_at: now, updated_at: now }
    end
    ids = Location.insert_all!(locations, returning: %i[id name_key], record_timestamps: false).to_a.to_h { [ it["name_key"], it["id"] ] }
    location_ids = locations.map { ids.fetch(it[:name_key]) }
    loans = pairs.zip(location_ids).map do |(_borrowed_by, from_key), location_id|
      { account_id: account.id, location_id:, from_location_id: from_key && places.fetch(from_key), created_at: now, updated_at: now }
    end
    Loan.insert_all!(loans, record_timestamps: false, returning: false)
    location_ids
  end
  private_class_method :write_slice!
end

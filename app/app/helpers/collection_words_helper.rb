# Which of a sentence's two readings a page or a result line says: the household collection's when the request works in it,
# else the own one, which a visitor gets too (spec 127 FR-1). Only pages and writes of a collection use it; a model
# chooses by its record's account instead (decision 6).
#
# @see file:tenancy-and-accounts.md
module CollectionWordsHelper
  # Whether the request's sentences take the household reading. A view asks it where a sentence has an apostrophe or a
  # quotation mark of its own: written as the template's text in each branch, the own one stays byte for byte what it was,
  # which {#by_collection}'s escaped string would not.
  #
  # @return [Boolean] false to a visitor
  def household_words? = Current.account&.shared? || false

  # The reading the working collection gets of a sentence that has two.
  #
  # @param own [String] what an own collection, and a visitor, reads
  # @param household [String] what the household collection reads
  # @return [String]
  def by_collection(own, household) = household_words? ? household : own

  # The words a result line that names no collection gains (decision 3).
  #
  # @return [String] " in the household collection", or ""
  def in_household_collection = by_collection("", " in the household collection")

  # Where a line says the copies it added went: the location, with the household collection named after it there, or the
  # collection itself for copies in no location.
  #
  # @param location [Location, nil] a place, or a zone with its parent loaded
  # @return [String] the words that follow "to"
  def added_to(location)
    location ? "#{location.label}#{in_household_collection}" : by_collection("your collection", "the household collection")
  end

  # The refusal of an add past the lot cap: the card search's quick add and the scanner's.
  #
  # @return [String]
  def full_lot_message = by_collection(Catalog::QuickAddsController::FULL_LOT, Catalog::QuickAddsController::HOUSEHOLD_FULL_LOT)

  # What a wish is now said to want, after a line that added to it or took from it.
  #
  # @param quantity [Integer] what the wish wants now
  # @return [String] "You now want 1,200." or "The household now wants 1,200."
  def now_wants(quantity)
    number = quantity.to_fs(:delimited)
    by_collection("You now want #{number}.", "The household now wants #{number}.")
  end

  # The tag of an added copy that has since changed, so its line can't be undone: number entry's and the scanner's.
  #
  # @return [String]
  def changed_in_collection = by_collection("Changed in your collection", "Changed in the household collection")

  # The link from the import's preview and its failure back to the collection page.
  #
  # @return [String]
  def back_to_collection_label = by_collection("Back to your collection", "Back to the household collection")

  # The placeholder and accessible name of the collection page's search field, in both its modes.
  #
  # @return [String]
  def collection_search_label = by_collection("Search your collection", "Search the household collection")
end

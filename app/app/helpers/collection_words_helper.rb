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

  # The working collection as a sentence names it (spec 127 FR-1), the one definition of the pair; a sentence that has
  # one in it is built from this. A model says its own by its record's account (decision 6).
  #
  # @return [String] "your collection" or "the household collection"
  def collection_words = by_collection("your collection", "the household collection")

  # The working collection's wishlist as a sentence names it, the one definition of the pair.
  #
  # @return [String] "your wishlist" or "the household wishlist"
  def wishlist_words = by_collection("your wishlist", "the household wishlist")

  # The name of swapping a proxy for a free copy (spec 070): the deck's row menu, and the title and heading of its page.
  #
  # @return [String] "Use my copy" or "Use a household copy"
  def use_copy_label = by_collection("Use my copy", "Use a household copy")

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
    location ? "#{location.label}#{in_household_collection}" : collection_words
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
  def changed_in_collection = "Changed in #{collection_words}"

  # The link from the import's preview and its failure back to the collection page.
  #
  # @return [String]
  def back_to_collection_label = "Back to #{collection_words}"

  # The placeholder and accessible name of the collection page's search field, in both its modes.
  #
  # @return [String]
  def collection_search_label = "Search #{collection_words}"
end

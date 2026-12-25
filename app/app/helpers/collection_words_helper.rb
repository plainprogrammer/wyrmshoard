# Which of a sentence's two readings a page or a result line says: the household collection's when the request works in it,
# else the own one, which a visitor gets too (spec 127 FR-1). Only pages and writes of a collection use it; a model
# chooses by its record's account instead (decision 6).
#
# @see file:tenancy-and-accounts.md
module CollectionWordsHelper
  # The reading the working collection gets of a sentence that has two.
  #
  # @param own [String] what an own collection, and a visitor, reads
  # @param household [String] what the household collection reads
  # @return [String]
  def by_collection(own, household) = Current.account&.shared? ? household : own

  # The words a result line that names no collection gains (decision 3).
  #
  # @return [String] " in the household collection", or ""
  def in_household_collection = by_collection("", " in the household collection")
end

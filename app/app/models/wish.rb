# One card a collector wants, with how many more they want (spec 110; spec 094 decision 7). A wish names a card
# (`identity`) and may name one of its printings (`entry`) and a finish. It is not a lot: nothing counts it as owned.
#
# @see file:collection-and-lots.md
class Wish < ApplicationRecord
  MAX_QUANTITY = 9_999
  MAX_PRICE_CENTS = 9_999_999_999 # 99,999,999.99 in the account's currency
  NOTE_LIMIT = 200

  belongs_to :account
  belongs_to :identity, class_name: "Catalog::Identity", foreign_key: :catalog_identity_id
  belongs_to :entry, class_name: "Catalog::Entry", foreign_key: :catalog_entry_id, optional: true

  # Adds a wish, or adds its quantity to the wish that matches it (spec 110 decision 1).
  #
  # @return [Wish] `previously_new_record?` is false when it merged
  # @raise [ActiveRecord::RecordInvalid] a broken rule, or a sum over 9,999
  def self.add!(account:, identity:, entry: nil, finish: nil, quantity: 1, max_price_cents: nil, note: nil) = raise(NotImplementedError)

  # How many more of a card an account wants, over all its wishes for it.
  #
  # @return [Integer] 0 with no account
  def self.wanted_quantity(account, identity) = raise(NotImplementedError)

  # Saves an edit, merging into the wish it now matches (spec 110 decision 2).
  #
  # @return [Wish] the survivor, not this wish when it merged
  # @raise [ActiveRecord::RecordInvalid] with the errors on this wish
  def revise!(entry:, finish:, quantity:, max_price_cents:, note:) = raise(NotImplementedError)
end

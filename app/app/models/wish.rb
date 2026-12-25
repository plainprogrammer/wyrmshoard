# One card a collector wants, with how many more they want (spec 110; spec 094 decision 7). A wish names a card
# (`identity`) and may name one of its printings (`entry`) and a finish. It is not a lot: nothing counts it as owned.
#
# Two wishes are one when they match (spec 110 decision 1): a printing wish on the printing and finish, whatever card it
# names, and an any-printing wish on the card and finish. The two partial unique indexes hold exactly that (decision 9).
# The model holds no finish rule: a stored wish is never revalidated against the catalog, so a refresh can't make it
# uneditable (decision 8), and the rule is the form's.
#
# @see file:collection-and-lots.md
class Wish < ApplicationRecord
  MAX_QUANTITY = 9_999
  MAX_PRICE_CENTS = 9_999_999_999 # 99,999,999.99 in the account's currency
  NOTE_LIMIT = 200
  # The two sentences the model and the form (`Wish::Form`) both say (spec 110 Error Scenarios).
  QUANTITY_MESSAGE = "Enter a number from 1 to 9,999."
  NOTE_MESSAGE = "Note must be at most 200 characters."

  belongs_to :account
  belongs_to :identity, class_name: "Catalog::Identity", foreign_key: :catalog_identity_id
  belongs_to :entry, class_name: "Catalog::Entry", foreign_key: :catalog_entry_id, optional: true

  normalizes :finish, :note, with: ->(value) { value.presence }

  validates :quantity, numericality: { only_integer: true, in: 1..MAX_QUANTITY, message: QUANTITY_MESSAGE }
  validates :max_price_cents, numericality: { only_integer: true, in: 0..MAX_PRICE_CENTS }, allow_nil: true
  validates :note, length: { maximum: NOTE_LIMIT, message: NOTE_MESSAGE }

  # A source may move a printing to another card, so every write to a printing wish takes the printing's present card
  # (spec 110 decision 1).
  before_validation { self.catalog_identity_id = entry.catalog_identity_id if entry }

  # Adds a wish, or adds its quantity to the wish that matches it (spec 110 decision 1). A merge replaces the price and the
  # note only when they are given. A request that loses a race on a unique index retries once and merges, as `Lot.add!`
  # does. All or nothing.
  #
  # @param account [Account] whose list it is
  # @param identity [Catalog::Identity] the card; ignored for a printing wish, which takes the printing's present card
  # @param entry [Catalog::Entry, nil] one printing, or nil for any
  # @param finish [String, nil] one finish, or nil for any; not judged here
  # @param quantity [Integer] how many more, from 1 to 9,999
  # @param max_price_cents [Integer, nil]
  # @param note [String, nil]
  # @return [Wish] `previously_new_record?` is false when it merged
  # @raise [ActiveRecord::RecordInvalid] a broken rule, or a sum over 9,999
  def self.add!(account:, identity:, entry: nil, finish: nil, quantity: 1, max_price_cents: nil, note: nil)
    tries = 0
    begin
      transaction(requires_new: true) do
        wish = new(account:, identity:, entry:, finish:, quantity:, max_price_cents:, note:)
        wish.validate! # the given values are judged before a merge can hide them in a sum
        existing = find_by(wish.matching)
        existing ? existing.combine!(wish) : wish.tap(&:save!)
      end
    rescue ActiveRecord::RecordNotUnique
      retry if (tries += 1) < 2
      raise
    end
  end

  # The name a row and every sentence about the wish use (spec 110 decision 5): the printing's name for a printing wish,
  # localized for a non-English printing, and the card's for any printing. Reads `entry` and `identity`, so preload them for a
  # list.
  #
  # @return [String]
  def card_name = entry ? entry.display_name : identity.name

  # How many more of a card an account wants, over all its wishes for it. One query.
  #
  # @param account [Account, nil]
  # @param identity [Catalog::Identity]
  # @return [Integer] 0 with no account
  def self.wanted_quantity(account, identity) = account ? account.wishes.where(identity:).sum(:quantity) : 0

  # Saves an edit, merging into the wish it now matches (spec 110 decision 2): the other wish stays, takes the summed
  # quantity and takes this edit's price and note when given, and this one is removed. With no merge, a nil price or note
  # clears the stored one.
  #
  # The row is reloaded under the write lock before anything is assigned, since this wish may have been read before another
  # request changed or removed it: without that, a second save of a merge would add its quantity twice, and a value equal
  # to the stale one would not be written. So call it on a wish with no unsaved changes.
  #
  # @param entry [Catalog::Entry, nil]
  # @param finish [String, nil]
  # @param quantity [Integer]
  # @param max_price_cents [Integer, nil]
  # @param note [String, nil]
  # @return [Wish] the survivor, not this wish when it merged
  # @raise [ActiveRecord::RecordInvalid] with the errors on this wish; nothing is written
  # @raise [ActiveRecord::RecordNotFound] when the wish has been removed; nothing is written
  def revise!(entry:, finish:, quantity:, max_price_cents:, note:)
    transaction do
      lock!
      # A printing wish turned to "any printing" names the printing's present card.
      self.catalog_identity_id = self.entry.catalog_identity_id if entry.nil? && self.entry
      assign_attributes(entry:, finish:, quantity:, max_price_cents:, note:)
      validate!
      other = self.class.where.not(id:).find_by(matching)
      next tap(&:save!) unless other

      other.combine!(self)
      destroy!
      other
    end
  rescue ActiveRecord::RecordInvalid => error
    errors.merge!(error.record.errors) unless error.record == self
    raise ActiveRecord::RecordInvalid, self
  end

  # The conditions that find the wishes this one is the same wish as (spec 110 decision 1), itself among them once saved.
  # A printing wish leaves the card out.
  #
  # @return [Hash]
  # @api private
  def matching
    conditions = { account_id:, catalog_entry_id:, finish: }
    catalog_entry_id ? conditions : conditions.merge(catalog_identity_id:)
  end

  # Takes another, unsaved or about-to-be-removed, wish into this one: the quantities are added, and its price and note
  # replace these when given.
  #
  # @param other [Wish] a validated wish that matches this one
  # @return [Wish] self
  # @raise [ActiveRecord::RecordInvalid] when the sum is over 9,999; nothing is written
  # @api private
  def combine!(other)
    update!(quantity: sum_with(other.quantity), max_price_cents: other.max_price_cents || max_price_cents,
      note: other.note || note)
    self
  end

  # Puts copies back on a wish that is on the list, as the Undo of a Got it does (spec 117 decision 8). The wish keeps its
  # own price and note and takes the given ones only where it has none. Writes, and adds again on each call. It adds to the
  # quantity as loaded, so call it on a wish read inside the current write transaction.
  #
  # @param more [Integer] how many to add
  # @param max_price_cents [Integer, nil]
  # @param note [String, nil]
  # @return [Wish] self
  # @raise [ActiveRecord::RecordInvalid] when the sum is over 9,999; nothing is written
  def put_back!(more, max_price_cents: nil, note: nil)
    update!(quantity: sum_with(more), max_price_cents: self.max_price_cents || max_price_cents, note: self.note || note)
    self
  end

  private
    # The quantity with `more` added, refused past the cap in the one sentence a merge and an Undo share.
    def sum_with(more)
      total = quantity + more
      return total if total <= MAX_QUANTITY

      wants = account&.shared? ? "The household already wants" : "You already want"
      errors.add(:quantity, "A wish can hold at most 9,999. #{wants} #{quantity.to_fs(:delimited)}.")
      raise ActiveRecord::RecordInvalid, self
    end
end

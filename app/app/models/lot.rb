# Copies of one catalog entry with the same finish, condition, price paid and location, owned by an account
# (spec 004 FR-6; the location is part of the identity, spec 032, ADR 0025). Finish and condition are values the collectible's vocabulary defines
# (Catalog.collecting_for); the core doesn't interpret them.
#
# A lot sits in a place or in a zone of a deck (spec 062, ADR 0028), never in a deck's own row: a deck holds copies only through
# its zones. The database can't state that (a foreign key names the table, and SQLite would need a trigger to look at the
# row's kind), so `location_is_the_accounts` does. A zone's id is part of the identity exactly as a place's is.
class Lot < ApplicationRecord
  MAX_QUANTITY = 9_999
  FULL_MESSAGE = "One lot can hold at most 9,999 copies.".freeze
  # Said when the quantity an edit's page showed is no longer the lot's (spec 139 decision 10).
  CHANGED = "This lot changed. Check the quantity and try again.".freeze
  # Said when the place an edit's page showed is no longer the lot's (spec 139 decision 10).
  MOVED = "This lot was moved. Check its location and try again.".freeze

  belongs_to :account
  belongs_to :entry, class_name: "Catalog::Entry", foreign_key: :catalog_entry_id
  belongs_to :location, optional: true # nil is unplaced (spec 032 decision 2)

  normalizes :finish, :condition, with: ->(value) { value.presence }

  validates :quantity, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :price_paid_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validate :quantity_within_cap, :finish_offered, :condition_known
  validate :location_is_the_accounts, if: :location_id_changed? # only a new place is checked: a bulk condition change saves many lots

  # The joins that put a lot's place, and for a zone its deck, on the lot's own row (spec 062 AC-6.4): the place, the place's
  # parent (a zone's deck, nothing for a place) and the parent's `decks` row, and for a loan location its `loans` row (one at
  # most) and the place the copies came from (spec 142). `LEFT` joins, so an unplaced lot stays.
  PLACE_JOIN = "LEFT JOIN locations ON locations.id = lots.location_id " \
               "LEFT JOIN locations parents ON parents.id = locations.parent_id " \
               "LEFT JOIN decks ON decks.location_id = parents.id " \
               "LEFT JOIN loans ON loans.location_id = locations.id " \
               "LEFT JOIN locations sources ON sources.id = loans.from_location_id".freeze
  # What a lot's place is made of, in the order `Location::Placement` reads it: the place's kind, name, comparison key and
  # zone key, then its deck's name and comparison key, the deck's collectible type and format, and a loan's source place's name
  # and comparison key. A reader that plucks these
  # takes them as one slice of the row, `row.last(PLACE_COLUMNS.size)`, and passes them to `Location::Placement`.
  PLACE_COLUMNS = %w[locations.kind locations.name locations.name_key locations.zone parents.name parents.name_key
                     decks.collectible_type decks.format sources.name sources.name_key].freeze

  # The lots with their place's own columns and, for a zone, its deck's, from one statement: what the export and the import
  # read, so a lot never names a place the account's lists lack (spec 062 AC-6.4). Pluck {PLACE_COLUMNS} with it; the SQL
  # joins the tables by name, so no other join of the caller may alias `locations`, `parents`, `decks`, `loans` or `sources`.
  #
  # @return [ActiveRecord::Relation<Lot>]
  scope :with_place, -> { joins(PLACE_JOIN) }

  # The lots that are free to use: in no deck zone, so unplaced or in a place. A lot in any zone of any deck, Considering
  # included, is in a deck and is not free (spec 057's "Free to use"; spec 070 decision 2). Proxies never change it. Written as
  # "no place or a place" and not as "not in a zone" because `NOT IN` over a NULL location is never true in SQL.
  #
  # Chain it on the account's lots (`account.lots.free`): it names no account itself, and the subselect is over places of any
  # account, which is safe because a lot's place is always its own account's (`location_is_the_accounts`).
  #
  # @return [ActiveRecord::Relation<Lot>]
  scope :free, -> { where(location_id: nil).or(where(location_id: Location.places.select(:id))) }

  # The lots lent to a member: in a loan location (spec 142 FR-2). Only a return changes one. Chain it on an account's lots,
  # as {.free} is chained.
  #
  # @return [ActiveRecord::Relation<Lot>]
  scope :borrowed, -> { where(location_id: Location.loans.select(:id)) }

  # The lots that are not lent, the unplaced ones among them: written as {.free} is, because `NOT IN` over a NULL location is
  # never true in SQL. Chain it on an account's lots.
  #
  # @return [ActiveRecord::Relation<Lot>]
  scope :not_borrowed, -> { where(location_id: nil).or(where.not(location_id: Location.loans.select(:id))) }

  before_validation { self.lot_key = self.class.key_for(finish, condition, price_paid_cents, location_id) }

  # The lot's identity as text (ADR 0025): an unplaced lot's key is what it was before locations; a placed lot's ends in the
  # location's id, not its name, so renaming a location keeps every key.
  def self.key_for(finish, condition, price_paid_cents, location_id = nil)
    key = [ finish, condition, price_paid_cents ].join("|")
    location_id ? "#{key}|#{location_id}" : key
  end

  # Adds copies, merging into the lot with the same identity (spec 004 AC-7.4, AC-9.3). SQLite
  # IMMEDIATE transactions serialise writers; the unique index backs that up, and a lost race
  # retries once so it merges instead of failing (AC-12.5).
  #
  # Every add goes through here, so this is where a plan's printing limit is asked (spec 174 decision 7), inside the write
  # and only for a new lot: a lot that exists holds its printing already. Merging, moving and Undo are not additions.
  #
  # @raise [ActiveRecord::RecordInvalid] when a value is refused or the lot would pass 9,999
  # @raise [Household::EntryLimit::Reached] when the printing is new to a household at its plan's ceiling; nothing is
  #   written, and a caller's transaction must not rescue it inside itself
  def self.add!(account:, entry:, quantity: 1, finish: nil, condition: nil, price_paid_cents: nil, location: nil)
    retried = false
    begin
      transaction do
        lot = find_or_initialize_by(account:, entry:, lot_key: key_for(finish.presence, condition.presence, price_paid_cents, location&.id))
        Household::EntryLimit.for(account)&.admit!(entry) if lot.new_record?
        lot.assign_attributes(finish:, condition:, price_paid_cents:, location:, quantity: lot.quantity.to_i + quantity.to_i)
        lot.save!
        lot
      end
    rescue ActiveRecord::RecordNotUnique
      raise if retried

      retried = true
      retry
    end
  end

  def self.owned_quantities(account, entry_ids)
    account.lots.where(catalog_entry_id: entry_ids).group(:catalog_entry_id).sum(:quantity)
  end

  # Edits this lot. If the new identity matches another lot of the same printing, the two merge and
  # the other survives with the summed quantity (spec 004 AC-10.2). Errors always end up on self.
  #
  # Before assigning anything it reads the lot again inside its write, so copies moved away since the caller read it are
  # not put back, and a lot moved meanwhile is not moved back (spec 139 decision 10). Call it on a record with no unsaved
  # change.
  #
  # @param attributes [Hash] what to change; the same may be given as keywords
  # @param shown_quantity [String, Integer, nil] the quantity the caller's page showed; blank is not checked
  # @param shown_location [String, Integer, nil] the id of the place the caller's page showed the lot in, `""` for none;
  #   nil is not checked. A move of every copy can keep the row and its quantity, so only the place says it moved
  # @return [Lot] the lot that now holds the copies: this one, or the one it merged into
  # @raise [ActiveRecord::RecordInvalid] with this lot: a value is refused, the merge would pass the cap, or what was shown
  #   no longer holds ({CHANGED} under `quantity`, {MOVED} under `location`, both of type `:stale`)
  # @raise [ActiveRecord::RecordNotFound] when the lot is gone or is no longer the account's
  def revise!(attributes = {}, shown_quantity: nil, shown_location: nil, **more)
    transaction do
      owner = account_id
      lock!
      raise ActiveRecord::RecordNotFound unless account_id == owner

      errors.clear
      errors.add(:quantity, :stale, message: CHANGED) if shows_other_quantity?(shown_quantity)
      errors.add(:location, :stale, message: MOVED) if shows_other_place?(shown_location)
      raise ActiveRecord::RecordInvalid, self if errors.any?

      assign_attributes(attributes.merge(more))
      validate!
      other = self.class.where(account_id:, catalog_entry_id:, lot_key:).where.not(id:).first
      next tap(&:save!) unless other

      other.quantity += quantity
      other.save!
      destroy!
      other
    end
  rescue ActiveRecord::RecordInvalid => error
    errors.merge!(error.record.errors) unless error.record == self
    raise ActiveRecord::RecordInvalid, self
  end

  # Whether +shown+, the quantity a page showed, is no longer this lot's. What a write of a lot asks, on the lot as it read it,
  # before it acts on a form (spec 139 decision 10, spec 154). A blank value shows nothing and is not checked; any other text
  # that is not the quantity is another one.
  #
  # @param shown [String, Integer, nil]
  # @return [Boolean]
  def shows_other_quantity?(shown) = shown.present? && shown.to_s != quantity.to_s

  # Whether +shown+, the id of the place a page showed this lot in, is no longer its place, as {#shows_other_quantity?}. `""`
  # shows no place and is checked; only nil shows nothing.
  #
  # @param shown [String, Integer, nil]
  # @return [Boolean]
  def shows_other_place?(shown) = !shown.nil? && shown.to_s != location_id.to_s

  # Removes the whole lot as it is now: it is read again inside the write, so a lot that has lost copies since the caller
  # read it gives up only what is left (spec 139 decision 10, AC-6.3).
  #
  # @return [Integer] the copies removed
  # @raise [ActiveRecord::RecordNotFound] when the lot is gone or is no longer the account's
  def remove!
    owner = account_id # before with_lock, which reads the lot again before it yields
    with_lock do
      raise ActiveRecord::RecordNotFound unless account_id == owner

      quantity.tap { destroy! }
    end
  end

  # Where the lot is, for people: nil when unplaced, the place's name, or "Deck › Zone" for a zone. The one reader of a lot's
  # place label (spec 062 decision 6); a list preloads `location: :parent` so it costs no query per lot.
  #
  # @return [String, nil]
  def place_label = location&.label

  # Whether the lot is lent to a member (spec 142). Reads the location; a list preloads it.
  #
  # @return [Boolean]
  def borrowed? = location&.loan? || false

  def price_paid = price_paid_cents && format("%.2f", price_paid_cents / 100r)

  def vocabulary = Catalog.collecting_for(entry.collectible_type)

  private
    def quantity_within_cap
      errors.add(:quantity, :too_many, message: FULL_MESSAGE) if quantity.to_i > MAX_QUANTITY
    end

    def finish_offered
      errors.add(:finish, "isn't available for this printing") if finish && vocabulary.finishes_for(entry).exclude?(finish)
    end

    def location_is_the_accounts
      return unless location && (location.account_id != account_id || location.deck?)

      errors.add(:location, account&.shared? ? "isn't one of the household collection's locations" : "isn't one of your locations")
    end

    def condition_known
      errors.add(:condition, "isn't a known condition") if condition && vocabulary.conditions.exclude?(condition)
    end
end

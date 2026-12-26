# A named place a collector keeps part of their collection (spec 029): a name, unique among the account's top-level
# locations by comparison key, in the database as well as here. Collectible-agnostic.
#
# A location has a `kind` (spec 062, ADR 0028): a `place` (the only kind there was), a `deck`, whose own data is a `decks`
# row, a `deck_zone`, a child of a deck that holds its copies, or a `loan`, which holds the copies of a household lent to a
# member and is named for them (spec 142, ADR 0039; see {Loan}). A top-level location is a place or a deck and shares one
# name space and the 500 limit with the others; a zone's name is unique within its deck, and neither a zone nor a loan counts
# toward the limit. Every list of "places" must say which kind it means: `places` for the Locations page and the export, `placeable` for a
# picker, the filter or a write that names a location, `top_level` for everything the collector names, and no scope when the
# reader follows a lot to where it is (a lot may sit in a zone).
# @see file:collection-and-lots.md
class Location < ApplicationRecord
  MAX_PER_ACCOUNT = 500
  KINDS = %w[place deck deck_zone loan].freeze
  # A loan's name is the borrower's, and a user's name is at most 100 characters (spec 142 decision 10).
  LOAN_NAME_LIMIT = 100
  ZONE_SEPARATOR = " › ".freeze
  MESSAGES = {
    blank: "Give the location a name.",
    control: "Names can't contain control characters.",
    too_long: "Names can be at most #{Name::MAX_LENGTH} characters."
  }.freeze
  # The one refusal of the limit, for a place and for a deck: it says decks count, wherever it shows (spec 062 AC-1.7a).
  FULL = "You can have at most #{MAX_PER_ACCOUNT} places and decks together.".freeze
  HOUSEHOLD_FULL = "The household collection can have at most #{MAX_PER_ACCOUNT} places and decks together.".freeze
  # The field error of a form whose chosen location went, or was never the collection's, in the own collection's words and
  # the household collection's (spec 127 decision 1).
  GONE = "That location isn't one of yours any more. Choose again.".freeze
  HOUSEHOLD_GONE = "That location isn't one of the household collection's any more. Choose again.".freeze
  # An id as text: at most 18 digits, no leading zero (a longer id overflows SQLite's 64-bit bind; spec 037 0.2.2). The one
  # definition for a filter value and for a write's location id.
  ID_TEXT = /\A[1-9]\d{0,17}\z/

  belongs_to :account
  belongs_to :parent, class_name: "Location", optional: true
  has_many :zones, -> { where(kind: "deck_zone") }, class_name: "Location", foreign_key: :parent_id, inverse_of: :parent,
    dependent: nil # the foreign key cascades from a deck to its zones
  has_one :deck, dependent: nil # a deck's own data; its row goes with the location (the foreign key cascades), see Deck#remove!
  has_many :lots, dependent: nil # a location that holds lots can't be deleted: the foreign key refuses it (spec 032 decision 3)

  def holdings = Holdings.new(self)

  # The plain places: what the Locations page lists and the export writes. A picker, the filter and a write that names a
  # location use `placeable`, which adds the zones of decks (spec 065 decision 1).
  scope :places, -> { where(kind: "place") }
  scope :decks, -> { where(kind: "deck") }
  scope :zones_of_decks, -> { where(kind: "deck_zone") }
  # The loan locations of a household collection: never a place, placeable, free or counted toward the limit (spec 142 FR-2).
  scope :loans, -> { where(kind: "loan") }

  # What a copy can be in: a place or a zone of a deck, never a deck's own row. Every picker, the filter and every write that
  # names a location go through this (spec 065 decision 1; ADR 0028's "a lot sits in a zone only").
  scope :placeable, -> { where(kind: %w[place deck_zone]) }

  # The place or zone with this id, for a write that names one, its parent loaded so a message can read its label. Call it on
  # the account's relation (`Current.account.locations.find_placeable!(id)`; a crossing calls it on the destination's
  # locations, {Household::Crossing}), so another account's id is not found either.
  # Text is checked before it is cast: `find("12abc")` would read it as 12.
  #
  # @param id [Integer, String, nil]
  # @return [Location]
  # @raise [ActiveRecord::RecordNotFound] for a deck's own row, a missing id, another account's and anything but an id
  def self.find_placeable!(id)
    raise ActiveRecord::RecordNotFound, "not a location id" unless id.to_s.match?(ID_TEXT)

    placeable.includes(:parent).find(id)
  end

  # The sentence for a location that isn't the account's any more, by whose collection it is (spec 127 decision 6): number
  # entry's field error and the scanner's "Set".
  #
  # @param account [Account, nil] nil reads as an own collection
  # @return [String]
  def self.gone_message(account) = account&.shared? ? HOUSEHOLD_GONE : GONE

  # The refusal of the limit on places and decks, by whose collection is full (spec 127 decision 6).
  #
  # @param account [Account, nil] nil reads as an own collection
  # @return [String]
  def self.full_message(account) = account&.shared? ? HOUSEHOLD_FULL : FULL

  # The refusal of a name another location of the account already has, by whose collection it is (spec 127 decision 6).
  #
  # @param name [String] the name as it would be stored
  # @param account [Account, nil] nil reads as an own collection
  # @return [String]
  def self.taken_message(name, account)
    holder = account&.shared? ? "The household collection already has" : "You already have"
    "#{holder} a location called “#{name}”."
  end

  # What the collector names and what the 500 limit counts: places and decks, never a zone or a loan.
  scope :top_level, -> { where(parent_id: nil).where.not(kind: "loan") }

  # What a household writes of a loan location's place, by the borrower's name (spec 142 AC-4.1).
  #
  # @param name [String] the borrower's name
  # @return [String]
  def self.borrowed_label(name) = "Borrowed by #{name}"

  # Whether this location is a place, a deck, a zone of a deck or a loan (the `kind` column in words).
  def place? = kind == "place"

  # (see #place?)
  def deck? = kind == "deck"

  # (see #place?)
  def zone? = kind == "deck_zone"

  # (see #place?)
  def loan? = kind == "loan"

  # "Izzet Tempo › Main" for a zone, "Borrowed by Sam" for a loan, the name for anything else: the one label wherever a
  # lot's place is shown (spec 062 D6, spec 142 AC-4.1). A zone needs its parent loaded; a list preloads it
  # (`includes(location: :parent)`).
  def label
    return Placement.label(name, parent.name) if zone?

    loan? ? self.class.borrowed_label(name) : name
  end

  # By comparison key then name, both in code-point order: SQLite compares UTF-8 text by bytes (decision 2).
  scope :ordered, -> { order(:name_key, :name) }

  validate :name_is_acceptable
  validate :kind_is_consistent
  validate :zone_key_is_the_formats, if: :zone?
  validate :name_is_free
  validate :account_has_room, on: :create

  # The name is stored as the normal form of what was assigned; the text as typed stays for a refused form to show.
  def name=(value)
    @typed = value.to_s
    super(Name.normalise(value))
    self.name_key = Name.key(name)
  end

  # Names a loan location for its borrower, as their name is stored and not as a place's name is reshaped (spec 142
  # decision 10). The comparison key sorts where the label does and is unique per row: U+0001 and a random token end it,
  # which no typed name can hold, so two loans of one name, and a place called "Borrowed by Sam", never collide. Assigning
  # writes nothing.
  #
  # @param value [String] the borrower's name
  def loan_name=(value)
    self[:name] = value
    self[:name_key] = "#{Name.key(self.class.borrowed_label(value))}\u0001#{SecureRandom.hex(8)}"
  end

  def typed = @typed || name.to_s

  # Two requests that race to add one name leave one location and one clean error: the unique index refuses the
  # second save, which answers false like a failed validation; save!, update! and create! raise RecordInvalid.
  def save(**)
    super
  rescue ActiveRecord::RecordNotUnique
    errors.add(:name, taken)
    false
  end

  def save!(**)
    super
  rescue ActiveRecord::RecordNotUnique
    errors.add(:name, taken)
    raise ActiveRecord::RecordInvalid, self
  end

  private
    def name_is_acceptable
      return loan_name_fits if loan?

      fault = Name.fault(name.to_s)
      errors.add(:name, MESSAGES.fetch(fault)) if fault
    end

    # A loan's name is a user's: only its length is judged, as the database's check judges it.
    def loan_name_fits
      errors.add(:name, "must be from 1 to #{LOAN_NAME_LIMIT} characters") unless name.to_s.length.between?(1, LOAN_NAME_LIMIT)
    end

    def name_is_free
      return if errors.any?

      errors.add(:name, taken) if self.class.where(account_id:, parent_id:, name_key:).where.not(id:).exists?
    end

    # What the schema can't state (spec 062 AC-9.5): a place and a deck have neither parent nor zone key; a zone has a parent
    # that is a deck of its account, so the tree is one level deep, and a zone key. (That the key is one of the deck's
    # format's needs the deck's data and is checked where a zone is built.)
    def kind_is_consistent
      return errors.add(:kind, "is not a kind of location") unless KINDS.include?(kind)

      if zone?
        errors.add(:parent, "must be a deck of the account") unless parent&.deck? && parent.account_id == account_id
        errors.add(:zone, "needs a zone key") if zone.blank?
      else
        errors.add(:parent, "is only for a zone of a deck") unless parent_id.nil?
        errors.add(:zone, "is only for a zone of a deck") unless self.zone.nil?
      end
    end

    # A zone's key is one of its deck's format's (spec 062 AC-9.5). It lets a zone go when the deck has no row or its format is
    # no longer registered: rename and removal of such a deck must still work, so a registration that went away fails open.
    def zone_key_is_the_formats
      return if errors.any? || zone.blank?

      deck = parent&.deck
      zones = deck && Catalog::Formats.zones_for(deck.collectible_type, deck.format)
      errors.add(:zone, "isn't a zone of the deck's format") if zones && zones.none? { it.key == zone }
    end

    # Write transactions are IMMEDIATE and validations run inside save's transaction, so counting and inserting is
    # one step per writer (AC-1.13). Only a new top-level row counts and is counted: a zone never does (spec 062 AC-5.9),
    # nor a loan (spec 142 AC-4.5).
    def account_has_room
      return if errors.any? || !parent_id.nil? || loan?

      errors.add(:name, self.class.full_message(account)) if self.class.top_level.where(account_id:).count >= MAX_PER_ACCOUNT
    end

    def taken = self.class.taken_message(name, account)
end

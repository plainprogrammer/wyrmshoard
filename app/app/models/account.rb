# The tenant: owns every piece of collection data. One per user, personal (spec 004 FR-3), and at most one shared per
# household, the household collection, which has no user (spec 123 decision 1, ADR 0036). The database holds the "at most
# one", by a unique index of the shared accounts.
class Account < ApplicationRecord
  has_one :user, dependent: nil
  # The household this account is in: a user's own account (personal) is in that user's household, and a shared account is
  # the household's. Required, and `NOT NULL` once spec 090's third migration has run.
  belongs_to :household
  # Every member's sittings in build mode here (spec 173 FR-4); the foreign keys cascade from the account and the deck too.
  # Before `lots` and `locations`, whose deletes they would otherwise follow one row at a time through those cascades.
  has_many :deck_build_sittings, class_name: "Deck::BuildSitting", dependent: :delete_all
  # Order matters: the foreign key from a lot to its location refuses deleting a location a lot is in, so the lots go first.
  # spec/models/account_spec.rb guards it (spec 032 AC-6.6).
  has_many :lots, dependent: :delete_all
  has_many :locations, dependent: :delete_all # the foreign key cascades too, as for `import_uploads` and `number_entries` (spec 029 AC-4.6)
  has_many :decks, dependent: nil # declared after `locations`; the foreign keys cascade (spec 062 AC-9.6)
  has_many :loans, dependent: nil # a household collection's; the foreign keys cascade from the account and the location (spec 142)
  has_many :deck_proxies, class_name: "Deck::Proxy", dependent: nil # declared after `locations` and `decks`; the foreign keys cascade (spec 068 AC-8.4)
  has_many :wishes, dependent: :delete_all # the foreign key cascades too (spec 110 AC-6.1)
  has_many :wish_acquisitions, class_name: "Wish::Acquisition", dependent: :delete_all # the foreign key cascades too (spec 117 AC-5.2)
  # Working state, one of each per member (spec 123 decision 9). Read one through {#scanner_sitting}, {#number_entry} and
  # {#import_upload}: a household collection holds several, and only the member's own is theirs.
  has_many :scanner_sittings, class_name: "Scanner::Sitting", dependent: :destroy
  has_many :number_entries, dependent: :destroy
  has_many :import_uploads, dependent: :destroy
  has_many :bulk_selections, dependent: nil # the foreign keys cascade; here for the apply to name them
  has_many :bulk_removals, dependent: nil

  # The currency every price of the account is shown in; a new account starts at the instance default (spec 038 decision 1–2).
  attribute :currency, :string, default: -> { default_currency_code }
  validates :currency, inclusion: { in: WyrmsHoard::Currency::SYMBOLS.keys, message: "Choose one of the listed currencies." }
  enum :kind, { personal: "personal", shared: "shared" }, default: :personal, validate: true
  validate :a_shared_account_has_no_user, if: :shared?

  # "Holds something" (spec 123): a copy, a place, a deck, which is a location too, or a wish. One condition of one query,
  # so it can be asked of an account or beside another condition about households.
  HOLDS_SOMETHING_SQL = %w[lots locations wishes].map { "EXISTS (SELECT 1 FROM #{it} WHERE #{it}.account_id = accounts.id)" }.join(" OR ").freeze

  # The accounts that hold something (see `HOLDS_SOMETHING_SQL`). Chainable.
  #
  # @return [ActiveRecord::Relation]
  scope :holding_something, -> { where(HOLDS_SOMETHING_SQL) }

  # The code a new account starts with: the instance default. The one read of it outside the initializer, so a visitor, who
  # has no account, is shown what a new account would see without a second reader of the setting (spec 101 decision 4;
  # `spec/currency_reads_spec.rb`).
  #
  # @return [String] one of `WyrmsHoard::Currency::SYMBOLS`' codes
  def self.default_currency_code = Rails.configuration.x.default_currency.code

  # A member's open scanner sitting in this collection (spec 123 decision 9). One query at each call, so a caller that
  # asks twice in a request keeps the answer.
  #
  # @param member [User, nil] whose; the account's own user unless given, which a household collection doesn't have
  # @return [Scanner::Sitting, nil] nil when they have none open here, or no member is known
  def scanner_sitting(member = user) = member && scanner_sittings.find_by(user_id: member.id)

  # A member's open number-entry list in this collection, as {#scanner_sitting} reads a sitting.
  #
  # @param member [User, nil]
  # @return [NumberEntry, nil]
  def number_entry(member = user) = member && number_entries.find_by(user_id: member.id)

  # A member's stored import upload for this collection, as {#scanner_sitting} reads a sitting.
  #
  # @param member [User, nil]
  # @return [ImportUpload, nil]
  def import_upload(member = user) = member && import_uploads.find_by(user_id: member.id)

  def copies_count = lots.sum(:quantity)

  # Whether it has a copy, a place, a deck (with or without proxies) or a wish (spec 123). One query at each call.
  #
  # @return [Boolean]
  def holds_something? = self.class.holding_something.exists?(id:)

  # What it holds, counted, for a page that lists it (spec 113's refusal to throw a household collection away). Places
  # leave out decks and their zones; wishes are counted as wishes, not as the copies they ask for. Four queries.
  #
  # @return [Hash{Symbol => Integer}] `:copies`, `:decks`, `:places` and `:wishes`
  def holdings = { copies: copies_count, decks: decks.count, places: locations.places.count, wishes: wishes.count }

  # What a price of this account is shown with: the code and the symbol (spec 038 decision 1).
  def currency_unit = WyrmsHoard::Currency.fetch!(currency, setting: "accounts.currency")

  private
    def a_shared_account_has_no_user
      errors.add(:user, "can't be set on a household collection") if user
    end
end

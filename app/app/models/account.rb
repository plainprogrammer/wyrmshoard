# The tenant: owns every piece of collection data. One per user (spec 004 FR-3).
class Account < ApplicationRecord
  has_one :user, dependent: nil
  # The household this account is in: a user's own account (personal) is in that user's household, and a shared account (none
  # exists yet, #384) is the household's. Required, and `NOT NULL` once spec 090's third migration has run.
  belongs_to :household
  # Order matters: the foreign key from a lot to its location refuses deleting a location a lot is in, so the lots go first.
  # spec/models/account_spec.rb guards it (spec 032 AC-6.6).
  has_many :lots, dependent: :delete_all
  has_many :locations, dependent: :delete_all # the foreign key cascades too, as for `import_uploads` and `number_entries` (spec 029 AC-4.6)
  has_many :decks, dependent: nil # declared after `locations`; the foreign keys cascade (spec 062 AC-9.6)
  has_many :deck_proxies, class_name: "Deck::Proxy", dependent: nil # declared after `locations` and `decks`; the foreign keys cascade (spec 068 AC-8.4)
  has_many :wishes, dependent: :delete_all # the foreign key cascades too (spec 110 AC-6.1)
  has_many :wish_acquisitions, class_name: "Wish::Acquisition", dependent: :delete_all # the foreign key cascades too (spec 117 AC-5.2)
  has_one :scanner_sitting, class_name: "Scanner::Sitting", dependent: :destroy
  has_one :number_entry, dependent: :destroy
  has_one :import_upload, dependent: :destroy
  has_many :bulk_selections, dependent: nil # the foreign keys cascade; here for the apply to name them
  has_many :bulk_removals, dependent: nil

  # The currency every price of the account is shown in; a new account starts at the instance default (spec 038 decision 1–2).
  attribute :currency, :string, default: -> { default_currency_code }
  validates :currency, inclusion: { in: WyrmsHoard::Currency::SYMBOLS.keys, message: "Choose one of the listed currencies." }
  enum :kind, { personal: "personal", shared: "shared" }, default: :personal, validate: true

  # The code a new account starts with: the instance default. The one read of it outside the initializer, so a visitor, who
  # has no account, is shown what a new account would see without a second reader of the setting (spec 101 decision 4;
  # `spec/currency_reads_spec.rb`).
  #
  # @return [String] one of `WyrmsHoard::Currency::SYMBOLS`' codes
  def self.default_currency_code = Rails.configuration.x.default_currency.code

  def copies_count = lots.sum(:quantity)

  # What a price of this account is shown with: the code and the symbol (spec 038 decision 1).
  def currency_unit = WyrmsHoard::Currency.fetch!(currency, setting: "accounts.currency")
end

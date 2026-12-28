# A member's list of number entry adds in one collection, open until Done (spec 026 decisions 4–6, spec 123 decision 9).
# A member has at most one per collection: the first add opens it, and Done deletes it with its lines, which are working
# state rather than collection data (left out of the export). SQLite's IMMEDIATE transactions serialise writers, so two
# adds can't both open a list or reuse a key.
# A line goes to the collection or to the wish list (spec 118), and one list holds both kinds (decision 8).
class NumberEntry < ApplicationRecord
  KEY_FORMAT = /\A[0-9a-f]{32}\z/
  SHOWN = 10
  # The one value of a request's `to` that sends a line to the wish list (spec 118 decision 2).
  WISHLIST = "wishlist"

  # One add's outcome: its line, and whether an earlier request with the same line key made it (decision 10).
  Added = Data.define(:line, :replayed)

  include MemberWorkingState

  belongs_to :account
  has_many :lines, class_name: "NumberEntry::Line", foreign_key: :number_entry_id, inverse_of: :list, dependent: :delete_all

  def self.new_line_key = SecureRandom.hex(16)

  # Where a request's `to` sends a line (spec 118 decision 2): only the wish list is named, anything else is the collection,
  # so an address that was typed or cut short never turns cards into wishes.
  #
  # @param value [Object] the request's value, or a destination already read
  # @return [String] {WISHLIST} or "collection"
  def self.destination(value) = value == WISHLIST ? WISHLIST : "collection"

  # Adds quantity copies of entry to the collection, in location (one of the account's, or none), or wants that many on
  # the wish list, at most once per line key in the member's list (FR-3, AC-2.11; spec 034; spec 118). Copies merge into
  # their lot through Lot.add! and wanted ones into the matching wish through Wish.add!; either raises RecordInvalid past
  # 9,999 (AC-4.4; spec 118 AC-2.8), and then nothing is recorded. A wish has no place, so a wish line leaves location
  # unread (spec 118 decision 4).
  #
  # @param account [Account] whose collection or wishes it is
  # @param user [User] whose list it goes on (spec 123 decision 9); the account's own user unless given
  # @param entry [Catalog::Entry]
  # @param quantity [Integer] from 1 to 9,999
  # @param finish [String, nil] nil for an entry that lists none
  # @param line_key [String] the form's key, as {new_line_key} makes it
  # @param location [Location, nil]
  # @param destination [String] read as {destination} reads it
  # @return [NumberEntry::Added] `replayed` when the key was already listed, and then nothing is written
  # @raise [ArgumentError] on a malformed line key
  # @raise [ActiveRecord::RecordInvalid] on a sum over 9,999, or with no member to hold the list
  # @raise [Household::EntryLimit::Reached] when a collection line brings a new printing past the plan's ceiling; nothing is
  #   written, the line and its list included
  def self.add!(account:, entry:, quantity:, finish:, line_key:, user: account.user, location: nil, destination: "collection")
    raise ArgumentError, "malformed line key" unless KEY_FORMAT.match?(line_key.to_s)

    to = self.destination(destination)
    transaction do
      list = find_or_create_by!(account:, user:)
      existing = list.lines.find_by(line_key:)
      next Added.new(line: existing, replayed: true) if existing

      target = if to == WISHLIST
        { wish: Wish.add!(account:, identity: entry.identity, entry:, finish:, quantity:) }
      else
        { lot: Lot.add!(account:, entry:, quantity:, finish:, location:) }
      end
      Added.new(line: list.lines.create!(account:, entry:, quantity:, finish:, line_key:, destination: to, **target), replayed: false)
    end
  end

  # Lines not undone, newest first, with what the page shows of each (AC-3.1).
  def kept_lines = lines.kept.newest_first.includes(:wish, lot: { location: :parent }, entry: :set)
end

# The Got it record: what is kept so that one Got it can be undone once (spec 117 decisions 8 and 9). It belongs to the
# session that made it, and a session has at most one usable record.
#
# `wish_data` is what the wish was before the Got it. A record without it is spent: its Undo was used, a later Got it
# superseded it, or an import replaced what it points at (decision 10). It is working state, left out of the export.
#
# @see file:collection-and-lots.md
class Wish::Acquisition < ApplicationRecord
  # The wish's columns a record keeps, beside the time the wish was made.
  WISH_COLUMNS = %w[catalog_identity_id catalog_entry_id finish max_price_cents note].freeze

  belongs_to :session
  belongs_to :account
  belongs_to :lot, optional: true # the lot the copies went into; emptied by the database when that lot is deleted
  belongs_to :wish, optional: true # the wish acted on; emptied by the database when that wish is deleted

  scope :usable, -> { where.not(wish_data: nil) }

  # Ends the chance to undo every Got it of an account, in any of its sessions (spec 117 decision 10). Writes each usable
  # record; safe to call twice and inside a transaction.
  #
  # @param account [Account]
  # @return [void]
  def self.end_for!(account) = account.wish_acquisitions.usable.find_each(&:spend!)

  # Ends the chance to undo the session's earlier Got it, before a new record is made (spec 117 decision 7). Safe to call
  # twice and inside a transaction.
  #
  # @param session [Session]
  # @return [void]
  def self.supersede!(session) = session.wish_acquisitions.usable.each(&:spend!)

  # What a wish was, to keep in `wish_data`, so that Undo can put a wish that went back as it was (spec 117 decision 8).
  # Reads the wish only.
  #
  # @param wish [Wish] a stored wish
  # @return [Hash{String => Object}] `catalog_identity_id`, `catalog_entry_id`, `finish`, `max_price_cents`, `note` and
  #   `created_at`, the last in ISO 8601 with microseconds, so the Newest order can be kept
  def self.snapshot(wish) = wish.attributes.slice(*WISH_COLUMNS).merge("created_at" => wish.created_at.iso8601(6))

  # Whether its Undo can still be tried: it keeps what the wish was. Says nothing of whether the copies are still there.
  #
  # @return [Boolean]
  def usable? = !wish_data.nil?

  # Ends the chance to undo this Got it. Writes the record; safe to call twice.
  #
  # @return [void]
  def spend! = update!(wish_data: nil)
end

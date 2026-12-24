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
  # An Undo of a record that is spent: already used, superseded by a later Got it, or ended by an import.
  NotUndoable = Class.new(StandardError)
  # An Undo whose lot is gone or holds fewer copies than the Got it added.
  CopiesChanged = Class.new(StandardError)
  # What an Undo did: the copies taken out, the printing they were of, what the wish now wants, and whether the lot went.
  Undone = Data.define(:quantity, :entry, :wanted, :lot_removed)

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

  # Takes this Got it back (spec 117 decision 8): the added copies out of the lot they went into, the lot removed when none
  # are left, the quantity back on the wish, and the record spent. One transaction, a savepoint inside a caller's: this record
  # is read again under the write lock, then the lot and the wish, and all is judged on those reads, so two requests for one
  # Undo act once. A refusal writes nothing. It leaves a bulk removal's Undo as it is: a caller that sees `lot_removed` ends those.
  #
  # Call it on a record found through the signed-in session, with no unsaved changes.
  #
  # @return [Undone]
  # @raise [NotUndoable] when the record is spent
  # @raise [CopiesChanged] when the lot is gone or holds fewer copies than were added
  # @raise [ActiveRecord::RecordInvalid] with the wish when the sum would pass 9,999, or with the lot when it no longer saves
  # @raise [ActiveRecord::RecordNotFound] when the record has been removed
  def undo!
    transaction(requires_new: true) do
      lock!
      raise NotUndoable unless usable?

      held = account.lots.find_by(id: lot_id)
      raise CopiesChanged unless held && held.quantity >= quantity

      entry = held.entry
      restored = restore_wish!
      removed = held.quantity == quantity
      removed ? held.destroy! : held.update!(quantity: held.quantity - quantity)
      spend!
      Undone.new(quantity:, entry:, wanted: restored.quantity, lot_removed: removed)
    end
  end

  # Ends the chance to undo this Got it. Writes the record; safe to call twice.
  #
  # @return [void]
  def spend! = update!(wish_data: nil)

  private
    # Puts the quantity back on a wish and returns that wish. The one place that chooses which (spec 117 decision 8): the
    # wish the Got it acted on while it is on the list, whatever was edited since; else a wish that now matches what that
    # one was, which keeps its own price and note; else what it was, made again with the time it was first made.
    def restore_wish!
      acted_on = account.wishes.find_by(id: wish_id)
      return acted_on.put_back!(quantity) if acted_on

      as_it_was = Wish.new(wish_data.merge("account" => account, "quantity" => quantity))
      matching = account.wishes.find_by(as_it_was.matching)
      return matching.put_back!(quantity, max_price_cents: as_it_was.max_price_cents, note: as_it_was.note) if matching

      as_it_was.tap(&:save!)
    end
end

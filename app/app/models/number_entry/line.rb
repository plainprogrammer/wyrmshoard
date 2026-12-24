# One added line of number entry (spec 026 FR-3): the entry, the quantity and finish, the form's line key and where they
# went: the lot the copies went into, or, for a wish line (spec 118), the wish they raised. A wish line has no lot and a
# collection line no wish. Either reference clears itself (on delete set null) when that record is removed or merged away.
class NumberEntry::Line < ApplicationRecord
  NotUndoable = Class.new(StandardError)

  belongs_to :list, class_name: "NumberEntry", foreign_key: :number_entry_id, inverse_of: :lines
  belongs_to :account
  belongs_to :entry, class_name: "Catalog::Entry", foreign_key: :catalog_entry_id
  belongs_to :lot, optional: true
  belongs_to :wish, optional: true

  # Where the line went (spec 118), asked as `to_wishlist?` and `to_collection?`.
  enum :destination, { collection: "collection", wishlist: "wishlist" }, prefix: :to, default: "collection", validate: true

  validates :lot, absence: true, if: :to_wishlist?
  validates :wish, absence: true, if: :to_collection?

  scope :kept, -> { where(undone_at: nil) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  # What the line added can be taken back while it isn't undone and what it went into still holds it. A collection line's
  # lot exists, is the account's, and holds at least as many copies (spec 026 decision 5, AC-3.4); a lot edited without a
  # merge still counts: the copies come out of it as it now is (AC-3.5). A wish line's wish exists, is the account's, still
  # names the line's printing and finish, and wants at least as many (spec 118 decision 7): an edit to another printing or
  # finish keeps the wish's id but makes it a different want. The list preloads lots and wishes, so showing it asks this
  # per line without a query.
  def undoable? = undone_at.nil? && (to_wishlist? ? wish_holds? : lot_holds?)

  # Takes back what the line added and marks it undone: the copies out of its lot (AC-3.2, AC-3.3), or the quantity off its
  # wish (spec 118 decision 6). A lot or wish left with none is removed; a wish keeps its price and note. Raises
  # NotUndoable when it was undone already or what it added has changed (AC-3.4).
  #
  # @return [Boolean] true only when a lot was removed, which is what ends the session's bulk Undo (spec 026 decision 5);
  #   always false for a wish line
  # @raise [NumberEntry::Line::NotUndoable]
  def undo!
    transaction do
      reload
      raise NotUndoable unless undoable?

      lot_removed = to_wishlist? ? take_from_wish! : take_from_lot!
      update!(undone_at: Time.current)
      lot_removed
    end
  end

  private
    def lot_holds? = lot.present? && lot.account_id == account_id && lot.quantity >= quantity

    def wish_holds?
      wish.present? && wish.account_id == account_id && wish.catalog_entry_id == catalog_entry_id && wish.finish == finish &&
        wish.quantity >= quantity
    end

    def take_from_lot!
      held = account.lots.find(lot_id) # the write goes through the account (multi-tenancy rule)
      removed = held.quantity == quantity
      removed ? held.destroy! : held.update!(quantity: held.quantity - quantity)
      removed
    end

    def take_from_wish!
      wanted = account.wishes.find(wish_id) # the write goes through the account (multi-tenancy rule)
      wanted.quantity == quantity ? wanted.destroy! : wanted.update!(quantity: wanted.quantity - quantity)
      false
    end
end

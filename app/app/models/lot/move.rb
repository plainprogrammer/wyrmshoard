# Moves some or all of a lot's copies to another location, or to none (spec 032 Story 3, decision 4). It is the Move copies
# form and the move: copies of one identity are one lot, so moving some is a split and moving all to a place that has the
# identity is a merge. All or nothing. Collectible-agnostic.
class Lot::Move
  include ActiveModel::Model
  include ActiveModel::Attributes

  CHOOSE = "Choose from 1 to %d copies.".freeze
  ALREADY_THERE = "Those copies are already there.".freeze

  attribute :copies, :string
  attr_reader :lot, :to

  validate :copies_in_range, :somewhere_else

  # +to+ is a Location of the lot's account, or nil for none. +shown_quantity+ and +shown_location+ are what the page that sent
  # the form showed of the lot, judged by {#call!} so that one form sent twice moves once (spec 154); a caller with no page
  # leaves them nil, which is not checked ({Lot#shows_other_quantity?}, {Lot#shows_other_place?}).
  def initialize(lot:, to:, copies: lot.quantity.to_s, shown_quantity: nil, shown_location: nil)
    super(copies:)
    @lot, @to, @shown_quantity, @shown_location = lot, to, shown_quantity, shown_location
  end

  def count = Integer(copies.to_s.strip, 10, exception: false)

  def location_id = to&.id.to_s # the To select's value

  # Returns the lot that now holds the copies. Raises ActiveRecord::RecordInvalid, with the reason on this form, and changes
  # nothing, when what was shown no longer holds ({Lot::StaleSend}, the one reason then given), the copies or the destination
  # are wrong or the result would pass the cap, and
  # ActiveRecord::RecordNotFound when the lot is gone or is no longer the account's.
  def call!
    # SQLite opens the transaction IMMEDIATE, so this is the only writer. The lot is read again under that lock and the move is
    # judged against it: the form was built from a lot read before the lock, and a second submit of it (two tabs, a double
    # click) would otherwise pass the range and "already there" checks on a quantity and a place that no longer hold, and
    # create or lose copies (plan review round 2, M1). The twin below is read under the same lock; the unique index on lot_key
    # stays the backstop. A lot deleted meanwhile, or whose row left the account, raises RecordNotFound (404).
    Lot.transaction do
      owner = lot.account_id # before the reload, which would follow the row to whatever account it names now
      lot.reload
      raise ActiveRecord::RecordNotFound unless lot.account_id == owner

      refuse_a_stale_send
      raise ActiveRecord::RecordInvalid, self unless valid?

      count == lot.quantity ? move_whole : split
    end
  rescue ActiveRecord::RecordInvalid => error
    raise if error.record.equal?(self)

    lot.reload # the transaction rolled back; the lot in memory may still hold the unsaved change
    errors.add(:copies, Lot::FULL_MESSAGE) if error.record.errors.of_kind?(:quantity, :too_many)
    raise ActiveRecord::RecordInvalid, self
  end

  private
    # Before the validations: what was typed for a lot that changed is not judged against the lot it has become.
    def refuse_a_stale_send
      stale = Lot::StaleSend.sentence(lot, quantity: @shown_quantity, location: @shown_location)
      return unless stale

      errors.add(:copies, stale)
      raise ActiveRecord::RecordInvalid, self
    end

    def move_whole
      other = twin
      return lot.tap { |moved| moved.update!(location: to) } unless other

      other.update!(quantity: other.quantity + lot.quantity) # the destination's lot survives, as Lot#revise! does (P6)
      lot.destroy!
      other
    end

    def split
      other = twin
      lot.update!(quantity: lot.quantity - count)
      return other.tap { |held| held.update!(quantity: held.quantity + count) } if other

      lot.account.lots.create!(entry: lot.entry, finish: lot.finish, condition: lot.condition, price_paid_cents: lot.price_paid_cents,
        location: to, quantity: count)
    end

    # The account's lot with this lot's identity in the destination, if there is one.
    def twin
      lot.account.lots.find_by(catalog_entry_id: lot.catalog_entry_id,
        lot_key: Lot.key_for(lot.finish, lot.condition, lot.price_paid_cents, to&.id))
    end

    def copies_in_range
      errors.add(:copies, format(CHOOSE, lot.quantity)) unless count&.between?(1, lot.quantity)
    end

    def somewhere_else
      errors.add(:location_id, ALREADY_THERE) if to&.id == lot.location_id
    end
end

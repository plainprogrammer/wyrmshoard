# Moves some or all of one lot's copies between a member's own collection and their household's shared one (spec 139
# FR-1, decisions 5 to 8), inside {Household::Crossing.write}. It is the move page's form and the move. All or nothing.
# Collectible-agnostic.
#
# What crosses is the copies: the printing, finish, condition, price paid as the number it is, and the count. The source
# lot's id never does: the destination gains the copies in its lot of that identity, or in a new row, and the source lot
# shrinks or is removed, so every record of the source that pointed at it loses the pointer as when a lot is removed.
#
# @example
#   Lot::Crossing.new(user: Current.user, to: "shared", stamp: params[:household_stamp], lot_id: params[:lot_id],
#     copies: form[:copies].to_s).call!
#
# @see file:tenancy-and-accounts.md
class Lot::Crossing
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :copies, :string

  attr_reader :user, :to, :stamp, :lot_id
  # What {#call!} did, each nil until it has succeeded: the copies moved and those left in the source lot, the
  # destination's lot that holds the moved ones, its entry loaded, and that lot's place or zone, nil for none.
  attr_reader :count, :remaining, :lot, :place

  # A move not yet made; {#call!} makes it. Reads and writes nothing.
  #
  # @param user [User] the signed-in member
  # @param to [String] the destination's kind, `"personal"` or `"shared"`
  # @param stamp [String, nil] what {Household::Crossing.stamp} gave the page
  # @param lot_id [String, Integer] a lot of the source
  # @param location_id [String, Integer, nil] a place or zone of the destination, nil or blank for none
  # @param copies [String, nil] how many, as typed. nil means all the lot holds when read inside the write, and is for
  #   callers in code: a controller passes its field as text, so an absent one is blank and refused
  # @param shown_quantity [String, nil] the lot's quantity as the page showed it, judged inside the write so that one form
  #   sent twice moves once (spec 154); blank is not checked
  # @param shown_location [String, nil] the id of the place the page showed the lot in, `""` for none; nil is not checked
  def initialize(user:, to:, stamp:, lot_id:, location_id: nil, copies: nil, shown_quantity: nil, shown_location: nil)
    super(copies:)
    @user, @to, @stamp, @lot_id, @location_id = user, to, stamp, lot_id, location_id
    @shown_quantity, @shown_location = shown_quantity, shown_location
  end

  # The destination's place or zone as the form's select holds it, "" for none.
  #
  # @return [String]
  def location_id = @location_id.to_s

  # Moves the copies. It reads the lot, the place and the destination's lot of that identity itself, inside the write. Call
  # it once. It joins a caller's transaction, under {Household::Crossing}'s rule: the caller lets an error leave it.
  #
  # @return [self]
  # @raise [ActiveRecord::RecordInvalid] with this form and the reason under `copies`: what was shown no longer holds
  #   ({Lot::StaleSend}, the one reason then given), the copies are out of range, the destination's lot would pass the cap, or
  #   the lot is one the catalog no longer offers
  # @raise [ActiveRecord::RecordNotFound] when the lot is not of the source or is lent to a member (spec 142 AC-4.3), or the
  #   location no place or zone of the destination
  # @raise [Household::Crossing::Refused] when the user may not make this crossing
  def call!
    Household::Crossing.write(user:, to:, stamp:) { |source, destination| move(source, destination) }
    self
  rescue ActiveRecord::RecordInvalid => error
    raise if error.record.equal?(self)

    # A lot refused its own save; the transaction has rolled back. Its reasons are this form's, under its one field.
    refused = error.record.errors
    (refused.of_kind?(:quantity, :too_many) ? [ Lot::FULL_MESSAGE ] : refused.full_messages).each { errors.add(:copies, it) }
    raise ActiveRecord::RecordInvalid, self
  end

  private
    def move(source, destination)
      held = source.lots.not_borrowed.find(lot_id)
      into = destination.locations.find_placeable!(location_id) if location_id.present?
      stale = Lot::StaleSend.sentence(held, quantity: @shown_quantity, location: @shown_location)
      refuse(stale) if stale
      moving = copies.nil? ? held.quantity : Integer(copies.strip, 10, exception: false)
      refuse(format(Lot::Move::CHOOSE, held.quantity)) unless moving&.between?(1, held.quantity)

      left = held.quantity - moving
      # The destination first: a lot that may not be saved there must stop the move before the source loses a copy.
      gained = gain(destination, held, into, moving)
      left.zero? ? held.destroy! : held.update!(quantity: left)
      @count, @remaining, @lot, @place = moving, left, gained, into
    end

    def refuse(sentence)
      errors.add(:copies, sentence)
      raise ActiveRecord::RecordInvalid, self
    end

    # The destination's lot of the same identity, or a new one, with the copies added.
    def gain(destination, held, into, moving)
      key = Lot.key_for(held.finish, held.condition, held.price_paid_cents, into&.id)
      gained = destination.lots.includes(:entry).find_by(catalog_entry_id: held.catalog_entry_id, lot_key: key) ||
        destination.lots.new(entry: held.entry, finish: held.finish, condition: held.condition, price_paid_cents: held.price_paid_cents,
          location: into, quantity: 0)
      gained.quantity += moving
      gained.tap(&:save!)
    end
end

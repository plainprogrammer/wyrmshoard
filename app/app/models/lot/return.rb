# "Mark returned" (spec 142 Story 5): some or all of one borrowed lot's copies go back to where its loan took them from. It
# is the page's form and the write, which is {Loan::Returning}'s. It writes the household collection only, so it is no
# crossing and any member of the household may. Collectible-agnostic.
# @see file:collection-and-lots.md
class Lot::Return
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :copies, :string

  # @return [Lot, nil] the borrowed lot as {#call!} read it inside the write, its entry loaded; set when it refuses too
  attr_reader :lot
  # @return [Integer, nil] the copies returned, nil until {#call!} has succeeded
  attr_reader :count

  # A return not yet made; {#call!} makes it. Reads and writes nothing.
  #
  # @param account [Account] the collection; a request passes `Current.account`, and only a household collection has a
  #   borrowed lot
  # @param lot_id [String, Integer] a borrowed lot of +account+
  # @param copies [String, nil] how many, as typed
  # @param shown_quantity [String, nil] the lot's quantity as the page showed it, judged inside the write so that one form
  #   sent twice returns once (spec 154); blank is not checked
  def initialize(account:, lot_id:, copies: nil, shown_quantity: nil)
    super(copies:)
    @account, @lot_id, @shown_quantity = account, lot_id, shown_quantity
  end

  # Returns the copies, in one transaction that reads the lot itself. Call it once.
  #
  # @return [self]
  # @raise [ActiveRecord::RecordInvalid] with this form and the reason under `copies`, nothing written: the lot no longer
  #   holds the quantity shown ({Lot::StaleSend}, the one reason then given), the copies are out of range, or the lot at the
  #   source would pass 9,999
  # @raise [ActiveRecord::RecordNotFound] when the lot is not a borrowed lot of the account
  def call!
    Lot.transaction do
      @lot = @account.lots.borrowed.includes(:location, entry: :set).find(@lot_id)
      refuse_a_stale_send
      asked = Integer(copies.to_s.strip, 10, exception: false)
      Loan::Returning.new(household: @account, picks: [ [ lot, asked ] ]).call!
      @count = asked
    end
    self
  rescue Lot::MoveIntoZone::Refused => error # outside the transaction, which has rolled back
    errors.add(:copies, error.reasons.value?(:cap) ? Lot::FULL_MESSAGE : format(Lot::Move::CHOOSE, lot.quantity))
    raise ActiveRecord::RecordInvalid, self
  end

  private
    def refuse_a_stale_send
      stale = Lot::StaleSend.sentence(lot, quantity: @shown_quantity)
      return unless stale

      errors.add(:copies, stale)
      raise ActiveRecord::RecordInvalid, self
    end
end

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
  def initialize(account:, lot_id:, copies: nil)
    super(copies:)
    @account, @lot_id = account, lot_id
  end

  # Returns the copies, in one transaction that reads the lot itself. Call it once.
  #
  # @return [self]
  # @raise [ActiveRecord::RecordInvalid] with this form and the reason under `copies`, nothing written: they are out of
  #   range, or the lot at the source would pass 9,999
  # @raise [ActiveRecord::RecordNotFound] when the lot is not a borrowed lot of the account
  def call!
    Lot.transaction do
      @lot = @account.lots.borrowed.includes(:location, entry: :set).find(@lot_id)
      asked = Integer(copies.to_s.strip, 10, exception: false)
      Loan::Returning.new(household: @account, picks: [ [ lot, asked ] ]).call!
      @count = asked
    end
    self
  rescue Lot::MoveIntoZone::Refused => error # outside the transaction, which has rolled back
    errors.add(:copies, error.reasons.value?(:cap) ? Lot::FULL_MESSAGE : format(Lot::Move::CHOOSE, lot.quantity))
    raise ActiveRecord::RecordInvalid, self
  end
end

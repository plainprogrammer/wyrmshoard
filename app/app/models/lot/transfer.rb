# Moves some or all of one lot's copies to another place, a zone of a deck or no location, as they are (spec 173 FR-3): what
# build mode's Cut, move, "One fewer", "One more" and Undo write. Unlike {Lot::Move} it judges neither the stored finish nor
# the stored condition, so a copy its collectible no longer offers can still leave a deck (spec 173 decision 9, AC-2.14),
# as bulk "Move to…" moves it. Copies of one identity are one lot, so they merge into the destination's lot, split off a
# new one, or, all of them with no twin there, take the row with them.
#
# A borrowed lot is the household's and only a return changes it (spec 142), so neither it nor a loan's location is taken.
# Takes the account explicitly; never reads `Current.account`. Collectible-agnostic.
# @see file:collection-and-lots.md
class Lot::Transfer
  # A move not yet made. Reads and writes nothing.
  #
  # @param account [Account] whose lot and place these are
  # @param lot [Lot] read inside the caller's write transaction: it is not read again here
  # @param to [Location, nil] a place or a zone of the account, nil for no location
  # @param count [Integer] from 1 to the lot's copies
  def initialize(account:, lot:, to:, count:)
    @account, @lot, @to, @count = account, lot, to, count
  end

  # Moves the copies, in one write that joins the caller's transaction. It reads the destination's lot and, for the refusal
  # of a borrowed lot, the lot's location.
  #
  # @return [Lot] the lot that now holds the moved copies: the destination's, or this one when its row moved
  # @raise [Lot::CapExceeded] when the destination's lot would pass 9,999; nothing is written
  # @raise [ArgumentError] for a count outside 1 to the lot's copies, another account's lot or place, a borrowed lot, a
  #   destination that holds no copies of its own, or the lot's own place
  def call!
    refuse_what_cannot_move
    Lot.transaction { @count == @lot.quantity && !twin? ? replace : merge }
  end

  private
    def refuse_what_cannot_move
      raise ArgumentError, "not a lot of the account" unless @lot.account_id == @account.id
      raise ArgumentError, "a borrowed lot only returns" if @lot.borrowed?
      raise ArgumentError, "not a place or zone of the account" unless destination?
      raise ArgumentError, "the lot is already there" if @to&.id == @lot.location_id
      raise ArgumentError, "not a count of the lot's copies" unless @count.is_a?(Integer) && @count.between?(1, @lot.quantity)
    end

    def destination? = @to.nil? || (@to.account_id == @account.id && (@to.place? || @to.zone?))

    def twin?
      @account.lots.exists?(catalog_entry_id: @lot.catalog_entry_id,
        lot_key: Lot.key_for(@lot.finish, @lot.condition, @lot.price_paid_cents, @to&.id))
    end

    # Saved without validations, here and in {#merge}: they would judge the finish and condition again. What else they
    # check is judged above, and the cap in {#merge}. Skipping them skips the callback that builds the key, so it is set.
    def replace
      @lot.location = @to
      @lot.lot_key = Lot.key_for(@lot.finish, @lot.condition, @lot.price_paid_cents, @to&.id)
      @lot.save!(validate: false)
      @lot
    end

    def merge
      gained = Loan.lot_gaining(account: @account, like: @lot, location: @to, count: @count)
      raise Lot::CapExceeded, gained if gained.quantity > Lot::MAX_QUANTITY

      gained.save!(validate: false)
      give_up
      gained
    end

    def give_up
      return @lot.destroy! if @count == @lot.quantity

      @lot.quantity -= @count
      @lot.save!(validate: false)
    end
end

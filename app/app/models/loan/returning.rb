# Gives borrowed copies back to where each loan took them from (spec 142 decisions 3 to 5), all or nothing: the source place,
# or no location when there was none or the place has been removed. It writes the household collection only, so a return from
# a deck and a "Mark returned" are the same write. Collectible-agnostic.
#
# No lot's row moves: the household's lot of that identity at the source gains the copies and the borrowed lot shrinks or is
# removed. A loan location that holds no lot goes, and its loan with it (decision 2). A return judges neither finish nor
# condition, so a copy the catalog no longer offers still comes back; only the 9,999 cap refuses it.
#
# It joins the caller's transaction (no savepoint): a caller never rescues a refusal inside it.
# @see file:collection-and-lots.md
class Loan::Returning
  # Every copy in those loans.
  #
  # @param household [Account] the household collection
  # @param loans [ActiveRecord::Relation<Loan>, Array<Loan>] loans of that collection
  # @return [Integer] the copies returned, 0 for no loan
  # @raise [Lot::MoveIntoZone::Refused] with nothing written, as {#call!}
  def self.all!(household:, loans:)
    Lot.transaction do
      lots = household.lots.borrowed.where(location_id: loans.map(&:location_id)).order(:id)
      new(household:, picks: lots.map { [ it, it.quantity ] }).call!
    end
  end

  # @param household [Account] the household collection
  # @param picks [Array<Array(Lot, Integer)>] pairs of a borrowed lot and the copies to return; a lot appears once; only the
  #   lot's id is used, the lot is read again
  # @raise [ArgumentError] when a lot is named twice (a programming error)
  def initialize(household:, picks:)
    ids = picks.map { |lot, _count| lot.id }
    raise ArgumentError, "a lot is named twice" unless ids.uniq.size == ids.size

    @household, @picks = household, picks.map { |lot, count| [ lot.id, count ] }
  end

  # Returns the picks, in one transaction.
  #
  # @return [Integer] the copies returned
  # @raise [Lot::MoveIntoZone::Refused] with nothing written: a reason by lot id, `:not_free` (no borrowed lot of the
  #   household), `:count`, or `:cap` (the lot at the source would hold more than 9,999; only the first such lot is named,
  #   because the returns stop there and roll back)
  def call!
    Lot.transaction do
      current = @household.lots.borrowed.where(id: @picks.map(&:first)).includes(:entry, :location).index_by(&:id)
      reasons = judge(current)
      raise Lot::MoveIntoZone::Refused, reasons if reasons.any?

      @picks.sum { |id, count| give_back(current.fetch(id), count) }
    end
  end

  private
    def judge(current)
      @picks.each_with_object({}) do |(id, count), reasons|
        lot = current[id]
        reason = if lot.nil? then :not_free
        elsif !count.is_a?(Integer) || !count.between?(1, lot.quantity) then :count
        end
        reasons[id] = reason if reason
      end
    end

    def give_back(borrowed, count)
      place = @household.loans.find_by!(location_id: borrowed.location_id).from_location
      gained = Loan.lot_gaining(account: @household, like: borrowed, location: place, count:)
      raise Lot::MoveIntoZone::Refused, { borrowed.id => :cap } if gained.quantity > Lot::MAX_QUANTITY

      # Without validating, here and below: the finish or condition may be one the catalog no longer offers (AC-5.8).
      gained.save!(validate: false)
      shrink(borrowed, borrowed.quantity - count)
      count
    end

    def shrink(borrowed, left)
      if left.positive?
        borrowed.quantity = left
        borrowed.save!(validate: false)
      else
        borrowed.destroy!
        borrowed.location.destroy! unless @household.lots.exists?(location_id: borrowed.location_id)
      end
    end
end

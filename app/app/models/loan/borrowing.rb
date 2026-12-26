# Lends chosen copies of a household's free lots to a member, for one zone of a deck of theirs (spec 142 FR-1, ADR 0039),
# all or nothing. It is the one write that makes a loan: the borrow from Add to deck and the household copy for a proxy both
# hand it the lots and counts, and it decides nothing about which lots or how many. Collectible-agnostic.
#
# No lot's row moves (decision 4): the loan's location gains the copies in its own lot of that identity and the source lot
# shrinks or is removed. There is one loan for the borrower, the zone and the source place (decision 2); the oldest takes the
# copies where two match, and an unlinked loan matches none.
#
# It touches two accounts, the household's and, by the zone it points at, the borrower's, so it runs inside
# {Household::Crossing.write}, which is where the membership is read. It joins the caller's transaction (no savepoint): a
# caller never rescues a refusal inside it.
# @see file:collection-and-lots.md
class Loan::Borrowing
  # @param household [Account] the household collection the copies are lent from
  # @param borrower [User] the signed-in member
  # @param zone [Location] a zone (kind `deck_zone`) of the borrower's own account
  # @param picks [Array<Array(Lot, Integer)>] pairs of a lot and the copies to lend; a lot appears once; only the lot's id is
  #   used, the lot is read again
  # @raise [ArgumentError] when the zone is no zone of the borrower's, +household+ is no household collection or a lot is
  #   named twice (programming errors: this makes the one key from a row of one account to a row of another)
  def initialize(household:, borrower:, zone:, picks:)
    raise ArgumentError, "not a zone" unless zone.zone?
    raise ArgumentError, "not a zone of the borrower's own collection" unless zone.account_id == borrower.account_id
    raise ArgumentError, "not a household collection" unless household.shared?

    ids = picks.map { |lot, _count| lot.id }
    raise ArgumentError, "a lot is named twice" unless ids.uniq.size == ids.size

    @household, @borrower, @zone, @picks = household, borrower, zone, picks.map { |lot, count| [ lot.id, count ] }
  end

  # Lends the picks, in one transaction: every lot is read again among the household's free lots and judged before the first
  # write.
  #
  # @return [Integer] the copies moved
  # @raise [Lot::MoveIntoZone::Refused] with nothing written: a reason by lot id, `:not_free`, `:count`, `:not_saveable` or
  #   `:cap` (the household would hold more than 9,999 borrowed copies of the lot's identity, spec 142 decision 16)
  def call!
    Lot.transaction do
      current = @household.lots.free.where(id: @picks.map(&:first)).includes(:entry).index_by(&:id)
      reasons = judge(current)
      raise Lot::MoveIntoZone::Refused, reasons if reasons.any?

      name = User.where(id: @borrower.id).pick(:name) # as stored now: a rename may have landed since the request began
      @picks.sum { |id, count| lend(current.fetch(id), count, name) }
    end
  end

  private
    # Every refused pick with its reason, none lent yet. The cap is on an identity over every loan, so picks of one identity
    # are counted together.
    def judge(current)
      asked = Hash.new(0)
      @picks.each_with_object({}) do |(id, count), reasons|
        lot = current[id]
        reason = if lot.nil? then :not_free
        elsif !count.is_a?(Integer) || !count.between?(1, lot.quantity) then :count
        elsif !lot.valid? then :not_saveable
        elsif past_the_cap?(lot, asked[identity(lot)] += count) then :cap
        end
        reasons[id] = reason if reason
      end
    end

    def identity(lot) = { catalog_entry_id: lot.catalog_entry_id, finish: lot.finish, condition: lot.condition, price_paid_cents: lot.price_paid_cents }

    def past_the_cap?(lot, asked) = @household.lots.borrowed.where(identity(lot)).sum(:quantity) + asked > Lot::MAX_QUANTITY

    def lend(source, count, name)
      loan = loan_from(source.location_id) || open_loan(source.location_id, name)
      Loan.lot_gaining(account: @household, like: source, location: loan.location, count:).save!
      left = source.quantity - count
      left.zero? ? source.destroy! : source.update!(quantity: left)
      count
    end

    def loan_from(place_id) = @household.loans.where(borrower_id: @borrower.id, zone_id: @zone.id, from_location_id: place_id).order(:id).first

    def open_loan(place_id, name)
      location = @household.locations.create!(kind: "loan", loan_name: name)
      @household.loans.create!(location:, borrower: @borrower, zone: @zone, from_location_id: place_id)
    end
end

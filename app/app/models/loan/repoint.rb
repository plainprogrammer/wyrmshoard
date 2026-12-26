# Points loans at another zone of their borrower's deck (spec 142 decision 12): what a change of format does with the loans
# of a zone it drops. Where a loan of the same borrower and source place already has the new zone, the copies join its lots
# by identity and the emptied loan goes, so one borrower, zone and source keep one loan. Collectible-agnostic.
#
# No cap refusal: the copies borrowed of one identity are already held to 9,999 over every loan (decision 16). As a return,
# it judges neither finish nor condition. It joins the caller's transaction.
# @see file:collection-and-lots.md
class Loan::Repoint
  # @param household [Account] the household collection the loans are in
  # @param loans [ActiveRecord::Relation<Loan>, Array<Loan>] linked loans of that collection
  # @param to_zone [Location] a zone of each borrower's own account
  # @raise [ArgumentError] when +to_zone+ is no zone, or a loan is not the collection's or its borrower is not the zone's
  #   account's (programming errors: `zone_id` is the one key from one account's row into another's)
  def initialize(household:, loans:, to_zone:)
    raise ArgumentError, "not a zone" unless to_zone.zone?

    @household, @loans, @to_zone = household, loans.to_a.sort_by(&:id), to_zone
    raise ArgumentError, "a loan is not of the household collection" unless @loans.all? { it.account_id == household.id }
    raise ArgumentError, "a loan's borrower is not the zone's" unless @loans.all? { it.borrower&.account_id == to_zone.account_id }
  end

  # Re-points the loans, in one transaction.
  #
  # @return [Integer] the copies in those loans, whether their loan moved or they joined another's
  def call!
    Loan.transaction { @loans.sum { repoint(it) } }
  end

  private
    def repoint(loan)
      lots = @household.lots.where(location_id: loan.location_id).includes(:entry).to_a
      copies = lots.sum(&:quantity)
      into = @household.loans.where(borrower_id: loan.borrower_id, zone_id: @to_zone.id, from_location_id: loan.from_location_id)
        .where.not(id: loan.id).order(:id).first
      into ? join(loan, lots, into) : loan.update!(zone: @to_zone)
      copies
    end

    def join(loan, lots, into)
      lots.each do |lot|
        Loan.lot_gaining(account: @household, like: lot, location: into.location, count: lot.quantity).save!(validate: false)
        lot.destroy!
      end
      loan.location.destroy! # and the loan with it, by the foreign key
    end
end

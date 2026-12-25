# Moves picked copies of a household's free lots into a borrower's loan for a zone. Runs inside the caller's crossing.
class Loan::Borrowing
  def initialize(household:, borrower:, zone:, picks:)
    @household, @borrower, @zone, @picks = household, borrower, zone, picks
  end

  # Lends the picks.
  #
  # @return [Integer] the copies moved
  # @raise [Lot::MoveIntoZone::Refused] with nothing written
  def call! = raise(NotImplementedError)
end

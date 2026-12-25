# A borrow (spec 142, ADR 0039): the row of one loan location of a household collection, saying who has its copies, in which
# deck zone, and which household place they came from. The copies are household lots in its `location`; there is one loan for
# a borrower, deck zone and source place, and it goes with its location when the last copy leaves.
#
# `zone_id` is the one key from a row of one account to a row of another: it points from the household's row into the
# borrower's deck. Read it only from the borrower's side, through {.linked}; no household page follows it. A loan with no
# borrower and no zone is unlinked: its copies stay marked with the borrower's name until a member marks them returned.
# Collectible-agnostic.
class Loan < ApplicationRecord
  belongs_to :account # the household collection
  belongs_to :location # of kind "loan"; its name is the borrower's
  belongs_to :borrower, class_name: "User", optional: true
  belongs_to :zone, class_name: "Location", optional: true # a zone of the borrower's own account
  belongs_to :from_location, class_name: "Location", optional: true # a household place; nil for none or one since removed

  # The loans a member's own decks may read (spec 142 FR-3): linked to one of +zones+, borrowed by the user of +owner+, in
  # the household collection of the household that user is in now. One statement; reads nothing until it is loaded.
  #
  # @param owner [Account] the signed-in member's own account; a household collection matches nothing
  # @param zones [ActiveRecord::Relation<Location>, Array<Integer>] zones of +owner+, or their ids
  # @return [ActiveRecord::Relation<Loan>]
  def self.linked(owner:, zones:)
    own = Account.personal.where(id: owner.id)
    # Across two accounts on purpose: both are found from the owner's own account, inside this statement.
    where(zone_id: zones, borrower_id: User.where(account_id: own.select(:id)).select(:id),
      account_id: Account.shared.where(household_id: own.select(:household_id)).select(:id))
  end

  # The copies in the locations of those loans. One statement.
  #
  # @param loans [ActiveRecord::Relation<Loan>] loans the caller may read; the sum names no account of its own
  # @return [Integer]
  def self.copies_of(loans) = Lot.where(location_id: loans.select(:location_id)).sum(:quantity)
end

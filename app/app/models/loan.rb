# A borrow (spec 142, ADR 0039): the row of one loan location of a household collection, saying who has its copies, in which
# deck zone, and which household place they came from. The copies are household lots in its `location`; there is one loan for
# a borrower, deck zone and source place, and it goes with its location when the last copy leaves.
#
# `zone_id` is the one key from a row of one account to a row of another: it points from the household's row into the
# borrower's deck. Read it only from the borrower's side, through {.linked}; no household page follows it. A loan with no
# borrower and no zone is unlinked: its copies stay marked with the borrower's name until a member marks them returned.
# Collectible-agnostic.
class Loan < ApplicationRecord
  # In {.deck_lots}, the zone a lot counts in: the loan's for a borrowed lot, the lot's own location for an owned one.
  ZONE_ID = Arel.sql("COALESCE(loans.zone_id, lots.location_id)")
  # In {.deck_lots}, 1 for a borrowed lot and 0 for an owned one.
  BORROWED = Arel.sql("loans.id IS NOT NULL")

  belongs_to :account # the household collection
  belongs_to :location # of kind "loan"; its name is the borrower's
  belongs_to :borrower, class_name: "User", optional: true
  belongs_to :zone, class_name: "Location", optional: true # a zone of the borrower's own account
  belongs_to :from_location, class_name: "Location", optional: true # a household place; nil for none or one since removed

  # The loans a member's own decks may read (spec 142 FR-3): linked to one of +zones+, borrowed by the user of +owner+, in
  # the household collection of the household that user is in now. One statement; reads nothing until it is loaded.
  #
  # @param owner [Account, Integer] the signed-in member's own account or its id; a household collection matches nothing
  # @param zones [ActiveRecord::Relation<Location>, Array<Integer>] zones of +owner+, or their ids
  # @return [ActiveRecord::Relation<Loan>]
  def self.linked(owner:, zones:)
    own = Account.personal.where(id: owner)
    # Across two accounts on purpose: both are found from the owner's own account, inside this statement.
    where(zone_id: zones, borrower_id: User.where(account_id: own.select(:id)).select(:id),
      account_id: Account.shared.where(household_id: own.select(:household_id)).select(:id))
  end

  # The lots that +owner+'s decks count in +zones+: the ones they own there, and the household's lots of the loans linked to
  # them (spec 142 AC-3.1), so that one grouped statement reads both and a member with no household pays nothing more for the
  # loans. Group by {ZONE_ID} and {BORROWED} to tell the zones and the two apart; each lot is in the relation once. Reads
  # nothing until it is used. A borrowed lot here is another account's row: read it for a deck of +owner+ only.
  #
  # @param owner [Account, Integer] the signed-in member's own account or its id; a household collection's own lots in its
  #   own zones are read, and no loan
  # @param zones [ActiveRecord::Relation<Location>, Array<Integer>] zones of +owner+, or a relation selecting their ids
  # @return [ActiveRecord::Relation<Lot>]
  def self.deck_lots(owner:, zones:)
    owned = Lot.where(account_id: owner, location_id: zones)
    borrowed = Lot.where(location_id: linked(owner:, zones:).select(:location_id))
    owned.or(borrowed).joins("LEFT JOIN loans ON loans.location_id = lots.location_id")
  end

  # The copies in the locations of those loans. One statement.
  #
  # @param loans [ActiveRecord::Relation<Loan>] loans the caller may read; the sum names no account of its own
  # @return [Integer]
  def self.copies_of(loans) = Lot.where(location_id: loans.select(:location_id)).sum(:quantity)

  # The copies lent to +user+ and still marked as theirs: what the confirmation of a departure says (spec 142 AC-6.1). Their
  # linked loans are all of the household they are in, since a departure unlinks them. One statement.
  #
  # @param user [User]
  # @return [Integer]
  def self.copies_borrowed_by(user) = copies_of(where(borrower_id: user.id))

  # Cuts +user+'s loans in a household collection from them and their deck (spec 142 decision 9, AC-6.2): what a departure
  # does, since neither the user nor the zone is deleted and no foreign key would. The copies stay in their loan locations,
  # which keep the name they have, and nothing links them again. It writes without loading a record, and joins the caller's
  # transaction. Safe to call twice.
  #
  # @param household [Account] the household collection +user+ is departing
  # @param user [User]
  # @return [void]
  def self.unlink!(household:, user:)
    # update_all: two columns of rows found by account and borrower, with nothing for a validation to judge.
    where(account_id: household.id, borrower_id: user.id).update_all(borrower_id: nil, zone_id: nil, updated_at: Time.current)
  end

  # Gives every loan location linked to +user+ their name as it is now (spec 142 decision 10, AC-6.4): the write that renames
  # a user calls it, inside its transaction. An unlinked loan keeps the name it had when it was cut. It writes the household
  # collection, whichever account the caller works in, and reads two rows and writes one for each loan.
  #
  # @param user [User]
  # @return [void]
  def self.relabel!(user)
    # Across accounts on purpose: found by the borrower, for the one write that renames them.
    where(borrower_id: user.id).includes(:location).find_each { it.location.update!(loan_name: user.name) }
  end

  # The account's lot of +like+'s identity in +location+ with +count+ more copies, built and not saved: the lot already
  # there, or a new one. It is how the household's lots gain copies when a loan is made, returned or joined, since no lot's
  # row moves (spec 142 decision 4), and how {Lot::Transfer} merges or splits in any collection (spec 173). Its key is set
  # here, so a caller may save it without validating (a return, a re-point or a transfer must not judge a finish or
  # condition the catalog no longer offers, decision 5); the cap is then the caller's to judge. Reads one row, so call it
  # inside the write's transaction.
  #
  # @param account [Account] the collection the copies are in; a loan's is the household's
  # @param like [Lot] the lot whose printing, finish, condition and price paid the copies have, its `entry` loaded or loadable
  # @param location [Location, nil] where the copies go, nil for no location
  # @param count [Integer] the copies gained
  # @return [Lot]
  # @api private
  def self.lot_gaining(account:, like:, location:, count:)
    lot_key = Lot.key_for(like.finish, like.condition, like.price_paid_cents, location&.id)
    account.lots.find_or_initialize_by(catalog_entry_id: like.catalog_entry_id, lot_key:).tap do |lot|
      lot.assign_attributes(entry: like.entry, finish: like.finish, condition: like.condition,
        price_paid_cents: like.price_paid_cents, location:, quantity: lot.quantity.to_i + count)
    end
  end
end

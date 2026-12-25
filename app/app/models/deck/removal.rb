# Removes a deck with its zones and proxies (spec 062) and gives its borrowed copies back to where they came from, in the same
# write (spec 142 decision 12, AC-5.5): the household has them again or the deck stays. The confirmation says how many, so a
# removal of a deck that has come to hold more than its page showed changes nothing (AC-8.7); the stamp can't tell, since
# households already showed when that page was drawn.
#
# A page drawn while households showed carries a stamp, and its removal is a crossing (`Household::Crossing`), which finds the
# deck again through the member's own collection. A page with no stamp (no household showing, or a household collection's deck)
# removes in one transaction, and refuses a deck that borrows, which it could not return. A lot left in a zone refuses the
# delete by the lots' foreign key (spec 062 AC-3.5), and the returns roll back with it. Collectible-agnostic.
# @see file:collection-and-lots.md
class Deck::Removal
  # @param deck [Deck] of the working collection
  # @param user [User] the signed-in member; read only with a stamp
  # @param shown [Integer] the borrowed copies the deck held when the page was drawn
  # @param stamp [String, nil] the page's `household_stamp`; only {#call!} judges it
  def initialize(deck:, user:, shown:, stamp: nil)
    @deck, @user, @shown, @stamp = deck, user, shown, stamp
  end

  # Returns the borrowed copies and removes the deck.
  #
  # @return [Integer] the copies returned
  # @raise [Household::Crossing::Refused] with nothing written: the stamp is not the member's household's now, the deck holds
  #   more borrowed copies than the page showed, or it borrows and there is no stamp
  # @raise [Lot::MoveIntoZone::Refused] with nothing written, when a return would put a household lot past 9,999
  # @raise [ActiveRecord::InvalidForeignKey] with nothing written, when a lot is in one of the deck's zones
  # @raise [ActiveRecord::RecordNotFound] with a stamp, when the deck is not one of the member's own collection
  def call!
    return remove_across if @stamp

    Deck.transaction do
      raise Household::Crossing::Refused if @deck.borrowed_copies.positive?

      @deck.remove!
      0
    end
  end

  private
    def remove_across
      Household::Crossing.write(user: @user, to: "shared", stamp: @stamp) do |own, household|
        deck = own.decks.includes(:location).find_by!(location_id: @deck.location_id)
        raise Household::Crossing::Refused if deck.borrowed_copies > @shown

        returned = Loan::Returning.all!(household:, loans: Loan.linked(owner: own, zones: deck.zones))
        deck.remove!
        returned
      end
    end
end

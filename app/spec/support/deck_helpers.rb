# Helpers for specs that need copies in a deck's zones (spec 062).
module DeckHelpers
  # A lot of +entry+ (a new Magic printing unless given) in the zone +zone_key+ of +deck+, merged as the collection merges it.
  def create_lot_in_zone(deck, zone_key, entry: create(:mtg_printing).entry, **attrs)
    Lot.add!(account: deck.account, entry:, location: deck.zone(zone_key), **attrs)
  end

  # Household copies of +entry+ lent to +member+ into the zone +zone_key+ of a deck of theirs, made as a borrow makes them
  # (spec 142): a household lot of +quantity+, all of it borrowed. The member must be in a household of two.
  #
  # @return [Integer] the copies lent
  def lend_to_zone(member, deck, zone_key, entry: create(:mtg_printing).entry, quantity: 1, **attributes)
    household = household_collection_of(member)
    source = create(:lot, account: household, entry:, quantity:, **attributes)
    Loan::Borrowing.new(household:, borrower: member, zone: deck.zone(zone_key), picks: [ [ source, quantity ] ]).call!
  end
end

RSpec.configure do |config|
  %i[model request system].each { |type| config.include DeckHelpers, type: }
end

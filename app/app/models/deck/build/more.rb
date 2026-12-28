# "One more" (spec 173 FR-3): one free copy of the row's printing goes into its zone, the one Add to deck would take first
# among that printing's free lots. Never another printing's (decision 2), a copy in a deck or the household's. It asks the
# row's own control, so the write refuses what the page draws as disabled, with the same words (AC-3.10).
# @see file:collection-and-lots.md
class Deck::Build::More < Deck::Build::Action
  private
    def perform(_row, _sitting)
      control = stepping_control
      raise Refused, control.refusal(entry) unless control.more

      lot = Lot::FreeCopies.by_printing(account:, entry_ids: [ entry.id ]).fetch(entry.id).first
      place = lot.location # read before the move, which may take the lot's own row into the zone
      record("more", "Added 1 #{name} from #{place_words(place)}.", lots: [ transfer(lot, to: zone, count: 1) ])
    end

    def remains?(_row) = true
end

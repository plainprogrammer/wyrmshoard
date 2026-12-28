# "One fewer" (spec 173 FR-3, AC-3.3): a proxy goes first, being only a slot, else one owned copy goes to the sitting's
# cuts place as it is. Of several lines or lots, the one with the higher id, the later made. Borrowed copies are never
# taken. The row leaves the zone with its last copy.
# @see file:collection-and-lots.md
class Deck::Build::Fewer < Deck::Build::Action
  private
    def perform(row, sitting)
      stepping_control
      # Refused for a proxy too, which goes nowhere: the page's − was drawn under another cuts line.
      refuse_another_cuts_place(sitting)
      row.lines.any? ? lower(row.lines.last) : take_out(row.lots.last, sitting.cuts_location)
    end

    def remains?(row) = row.owned + row.borrowed + row.proxy > 1

    def lower(line)
      line.lower_by!(1)
      record("fewer", "Removed 1 proxy of #{name}.", proxies: [ { "finish" => line.finish, "from" => zone.id, "to" => nil, "count" => 1 } ])
    end

    def take_out(lot, place)
      record("fewer", "Took 1 #{name} out to #{place_words(place)}.", lots: [ transfer(lot, to: place, count: 1) ])
    end
end

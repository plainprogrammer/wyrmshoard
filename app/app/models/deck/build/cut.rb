# Cut (spec 173 FR-3): a row's owned copies go to the sitting's cuts place, or to no location, as they are, and its
# proxies are removed, a proxy being only a slot. Borrowed copies stay in the row.
# @see file:collection-and-lots.md
class Deck::Build::Cut < Deck::Build::Action
  private
    def perform(row, sitting)
      refuse_another_cuts_place(sitting)
      place = sitting.cuts_location
      lots = row.lots.map { transfer(it, to: place, count: it.quantity) }
      proxies = row.lines.map do |line|
        line.destroy!
        { "finish" => line.finish, "from" => zone.id, "to" => nil, "count" => line.quantity }
      end
      record("cut", "#{sentence(row, place)}#{staying(row.borrowed)}", lots:, proxies:)
    end

    def sentence(row, place)
      return "Cut #{name}: removed #{proxy_words(row.proxy)}." if row.owned.zero?

      removed = " and removed #{proxy_words(row.proxy)}" if row.proxy.positive?
      "Cut #{counted(row.owned)} to #{place_words(place)}#{removed}."
    end
end

# A move button (spec 173 FR-3): a row's owned copies and proxies go to another zone of the deck as they are, merging
# into that zone's lots and proxy lines. Borrowed copies stay in the row. No copy limit or zone size is judged: Check deck
# is on demand (FR-2).
# @see file:collection-and-lots.md
class Deck::Build::Move < Deck::Build::Action
  # (see Deck::Build::Action#initialize)
  # @param to [Location] the zone the row is moved to, one of the deck's
  def initialize(to:, **row)
    super(**row)
    @to = to
  end

  private
    def perform(row, _sitting)
      raise ActiveRecord::RecordNotFound, "not a move the page offers" unless offered?

      lots = row.lots.map { transfer(it, to: @to, count: it.quantity) }
      proxies = row.lines.map { move_line(it) }
      record("move", "Moved #{counted(row.owned + row.proxy)} to #{@to.name}.#{staying(row.borrowed)}", lots:, proxies:)
    end

    # Asked of the page's own controls, so that the write takes what the page draws and no other pair of zones.
    def offered?
      build = Deck::Build.new(deck, account:)
      page_zone = build.zones.find { it.id == zone.id }
      page_row = page_zone.groups.flat_map(&:rows).find { it.entry.id == entry.id }
      build.control(page_zone, page_row).targets.any? { it.id == @to.id }
    end

    # Into the target's line of that printing and finish, or the line itself moves. Its finish is not judged again: the
    # model judges only a changed one (spec 068).
    def move_line(line)
      moved = { "finish" => line.finish, "from" => zone.id, "to" => @to.id, "count" => line.quantity }
      into = Deck::Proxy.find_by(account_id: account.id, location_id: @to.id, catalog_entry_id: entry.id, finish: line.finish)
      if into
        raise Refused, Deck::Proxy::FULL_MESSAGE if into.quantity + line.quantity > Deck::Proxy::MAX_QUANTITY

        into.change_quantity!(into.quantity + line.quantity)
        line.destroy!
      else
        line.update!(location_id: @to.id)
      end
      moved
    end
end

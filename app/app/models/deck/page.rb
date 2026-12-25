# One deck's page (spec 066, spec 068, spec 142): its zones in the format's order, each with the printings the account owns in
# it, has borrowed from the household into it, or has a proxy of in it, grouped as the collectible's vocabulary groups them, and the counts. Reads only; needs the deck, which came
# from the signed-in account's decks, so every read is scoped to it by value and costs no extra statement.
#
# Reads in a bounded number of statements however many zones, rows, lots, loans and proxies the deck has: the zones, the lots'
# copies owned and borrowed summed per zone and printing, the proxies, the printings with their sets, and the extension records once per collectible
# type (at most 6 statements with the deck's location loaded, 3 for a deck with no lots and no proxies; spec 068 AC-2.10). A row
# is one printing in one zone: its lots of every finish, condition and price are summed, owned and borrowed apart, and its
# proxies of every finish are listed as lines (spec 066 decision 2).
# @see file:collection-and-lots.md
class Deck::Page
  # One proxy of a card row: its id (the menu's links), its finish (nil when the printing lists none) and its quantity.
  Line = Data.define(:id, :finish, :quantity)
  # One printing in one zone: the entry (its set and extension loaded), the copies owned, the household's copies borrowed into
  # the zone, the zone's proxies of it (one line per finish) and the vocabulary's answer.
  Row = Data.define(:entry, :owned, :borrowed, :lines, :answer) do
    def initialize(entry:, owned:, lines:, answer:, borrowed: 0) = super

    # The proxies of the printing in the zone, every finish added up.
    def proxy = lines.sum(&:quantity)

    # Owned plus borrowed plus proxy: the Total column.
    def total = owned + borrowed + proxy

    # Whether the replacement items of a proxy row are offered: they need the printing's collectible's vocabulary (spec 070
    # decision 1), so a printing whose collectible the instance no longer registers has Change and Remove only.
    def replaceable? = Deck::Proxy.replaceable?(entry)
  end
  # The rows under one group's name; a nil name is the flat group of a collectible that answers nothing.
  Group = Data.define(:name, :rows) do
    # The owned copies in the group.
    def owned = rows.sum(&:owned)

    # The borrowed copies in the group.
    def borrowed = rows.sum(&:borrowed)

    # The proxies in the group.
    def proxy = rows.sum(&:proxy)

    # Owned plus borrowed plus proxy: the group row's count.
    def total = owned + borrowed + proxy
  end
  # One zone: its location and its groups in the extension's order.
  Zone = Data.define(:location, :groups) do
    # The zone location's id.
    def id = location.id

    # The zone's shown name.
    def name = location.name

    # The owned copies in the zone.
    def owned = groups.sum(&:owned)

    # The borrowed copies in the zone.
    def borrowed = groups.sum(&:borrowed)

    # The proxies in the zone.
    def proxy = groups.sum(&:proxy)

    # Owned plus borrowed plus proxy.
    def total = owned + borrowed + proxy

    # Whether the zone holds no lot, borrowed or owned, and no proxy.
    def empty? = groups.empty?
  end

  attr_reader :deck

  # @param deck [Deck] a deck of the signed-in account, its location loaded to keep the read count
  def initialize(deck)
    @deck = deck
  end

  # The zones in the format's order; a zone the format does not list, and every zone of a format the instance no longer
  # registers, follows by id. Read once.
  #
  # @return [Array<Zone>]
  def zones = @zones ||= build_zones

  # The owned copies in every zone, Considering included.
  #
  # @return [Integer]
  def owned = zones.sum(&:owned)

  # The household's copies borrowed into any zone, Considering included (spec 142). Never counted as owned.
  #
  # @return [Integer]
  def borrowed = zones.sum(&:borrowed)

  # The proxies in every zone, Considering included (quantities).
  #
  # @return [Integer]
  def proxy = zones.sum(&:proxy)

  # The deck's cards: owned and borrowed copies plus proxies (spec 060 decision 12, spec 142 decision 6).
  #
  # @return [Integer]
  def total = owned + borrowed + proxy

  # Whether the household of the deck's owner holds a free copy of the card, in any printing, so that a proxy row offers "Use a
  # household copy" (spec 142 AC-2.1). One statement for all the page's rows, made when first asked.
  #
  # @param entry [Catalog::Entry] the printing of a row that has a proxy
  # @return [Boolean] false for a deck of a household collection and while the household holds none
  def household_free?(entry) = household_free_identities.include?(entry.catalog_identity_id)

  private
    # The cards of the proxy rows that the household of the deck's own account has a free copy of. The household collection is
    # found from that account inside the statement; a deck of a household collection matches none.
    def household_free_identities
      @household_free_identities ||= begin
        asked = zones.flat_map { |zone| zone.groups.flat_map(&:rows) }.reject { it.lines.empty? }.map { it.entry.catalog_identity_id }
        own = Account.personal.where(id: deck.account_id)
        # Across two accounts on purpose: the owner's household's collection, from the owner's own account.
        Lot.where(account_id: Account.shared.where(household_id: own.select(:household_id)).select(:id)).free
          .joins(:entry).where(catalog_entries: { catalog_identity_id: asked.uniq }).distinct.pluck("catalog_entries.catalog_identity_id").to_set
      end
    end

    def build_zones
      locations = ordered_locations
      copies = copies_by_zone_and_entry(locations)
      proxies = proxies_by_zone_and_entry(locations)
      entries = entries_for((copies.keys + proxies.keys).map(&:last).uniq)
      locations.map { |location| Zone.new(location:, groups: groups_for(location, entries, copies, proxies)) }
    end

    def ordered_locations
      keys = Catalog::Formats.zones_for(deck.collectible_type, deck.format)&.map(&:key) || []
      deck.zones.to_a.sort_by { |zone| [ keys.index(zone.zone) || keys.size, zone.id ] }
    end

    # One grouped statement: { [zone id, entry id] => [owned, borrowed] }. The account is the deck's, by value; the borrowed
    # copies are the household's lots of the loans linked to these zones ({Loan.deck_lots}).
    def copies_by_zone_and_entry(locations)
      lots = Loan.deck_lots(owner: deck.account_id, zones: locations.map(&:id))
      sums = lots.group(Loan::ZONE_ID, "lots.catalog_entry_id", Loan::BORROWED).sum("lots.quantity")
      sums.each_with_object({}) do |((zone_id, entry_id, borrowed), count), copies|
        (copies[[ zone_id, entry_id ]] ||= [ 0, 0 ])[borrowed] = count
      end
    end

    # One statement: { [zone id, entry id] => [Line] }, the proxies of the deck's zones by value (the account and the zones'
    # ids), in id order.
    def proxies_by_zone_and_entry(locations)
      Deck::Proxy.where(account_id: deck.account_id, location_id: locations.map(&:id)).order(:id)
        .pluck(:location_id, :catalog_entry_id, :id, :finish, :quantity)
        .group_by { |zone_id, entry_id, *| [ zone_id, entry_id ] }
        .transform_values { |rows| rows.map { |_zone, _entry, id, finish, quantity| Line.new(id:, finish:, quantity:) } }
    end

    # The printings in the order a zone lists them, with sets and extension records: two statements and one per type.
    def entries_for(ids)
      return [] if ids.empty?

      entries = Catalog::Entry.where(id: ids).joins(:set).preload(:set).order(
        Catalog::Entry::DISPLAY_NAME_SQL, Catalog::Set.arel_table[:code].asc,
        Catalog::Entry::NUMBER_HAS_DIGITS_FIRST, Catalog::Entry::NUMBER_VALUE,
        Catalog::Entry.arel_table[:number].asc, Catalog::Entry.arel_table[:language].asc
      ).to_a
      Catalog::Entry.preload_extensions(entries.select { Catalog.sources.key?(it.collectible_type) }) # a type with no source has no extension model to ask
      entries # preload_extensions returns what it was given, so the entries of a type with no source are not dropped
    end

    # The zone's rows in the printings' order, grouped by the vocabulary's position (a row with none last), each group
    # named by its answer. A printing with a proxy or a borrowed copy and no owned one has a row too.
    def groups_for(location, entries, copies, proxies)
      rows = entries.filter_map do |entry|
        held = copies[[ location.id, entry.id ]]
        lines = proxies.fetch([ location.id, entry.id ], [])
        next if held.nil? && lines.empty?

        owned, borrowed = held || [ 0, 0 ]
        Row.new(entry:, owned:, borrowed:, lines:, answer: Catalog::DeckCards.answer(deck.collectible_type, entry, deck.format))
      end
      rows.group_by { it.answer.position }.sort_by { |position, _| position || Float::INFINITY }
        .map { |_position, in_group| Group.new(name: in_group.first.answer.group, rows: in_group) }
    end
end

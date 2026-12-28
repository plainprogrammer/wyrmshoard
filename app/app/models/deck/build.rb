# What a deck's build page reads (spec 173 FR-1, FR-2): the deck page's zones and rows, the counted zone's count against
# the collectible's target, the other targets and what each row's controls do. A plain object built once a request, or
# once inside an action's write, so that the page and the write judge a row the same way. Reads only, and lazily.
#
# Its statements don't grow with rows, lots, proxies or zones (spec 173 AC-6.4): {Deck::Page}'s, one for the free copies
# of every printing with their places, and one for those printings' finishes. Copy limits are asked of the rules Check
# deck judges ({Catalog::DeckChecks.copy_limits}), so the two can't disagree. Collectible-agnostic.
# @see file:collection-and-lots.md
class Deck::Build
  # The counted zone's figure: its name, the cards of the deck's collectible in it (and their owned, borrowed and proxy
  # parts) and the target with how it is read, both nil for none.
  Count = Data.define(:name, :total, :target, :bound, :owned, :borrowed, :proxy) do
    # The cards still short of an exact size or a minimum.
    #
    # @return [Integer, nil] nil with no target, at or above it, and for a maximum
    def to_go = (target - total if %i[exact min].include?(bound) && target && total < target)

    # The cards past an exact size or a maximum.
    #
    # @return [Integer, nil] nil with no target, at or below it, and for a minimum
    def over = (total - target if %i[exact max].include?(bound) && target && total > target)
  end
  # Another zone's figure: its name, its cards of the deck's collectible and its target, nil to show the number alone.
  Other = Data.define(:name, :total, :target)
  # What one row's controls do. `targets` are the zones it has a move button to. `steps` says it has a stepper, whose
  # buttons are `fewer` and `more`; `reason` is why `more` is disabled (`:limit`, `:no_copy` or `:not_saveable`) and
  # `limit` the card's limit, which the `:limit` sentence names. `free_place` (nil for no location) and `free_count` are
  # where the next copy comes from and the printing's free copies there. `movable` says the row has buttons at all: one
  # of borrowed copies only has none (spec 173 decision 4).
  Control = Data.define(:targets, :steps, :fewer, :more, :reason, :limit, :free_place, :free_count, :movable) do
    # Whether the row has Cut and move buttons.
    #
    # @return [Boolean]
    def movable? = movable

    # Why "One more" is disabled, in words (spec 173 AC-3.7, AC-3.8, AC-3.12): the row's line, and what the write of a
    # "One more" sent anyway is refused with (AC-3.10).
    #
    # @param entry [Catalog::Entry] the row's printing, which the refusal of an unmovable copy names, its set loaded
    # @return [String, nil] nil while nothing disables it
    def refusal(entry)
      case reason
      when :limit then limit_words
      when :no_copy then "No free copy of this printing to add."
      when :not_saveable then Deck::Addition.unmovable_message(entry)
      end
    end

    private def limit_words
      return "At the limit: #{limit.reason}." if limit.reason

      "At the limit of #{ActiveSupport::NumberHelper.number_to_delimited(limit.count)} #{limit.count == 1 ? 'copy' : 'copies'}."
    end
  end

  attr_reader :deck

  # @param deck [Deck] a deck of +account+, its location loaded to keep the read count
  # @param account [Account] the working collection, whose free copies "One more" takes
  def initialize(deck, account: deck.account)
    @deck, @account = deck, account
  end

  # The deck page the build page is drawn from.
  #
  # @return [Deck::Page]
  def page = @page ||= Deck::Page.new(deck)

  # The deck's zones with their rows, in page order.
  #
  # @return [Array<Deck::Page::Zone>]
  def zones = page.zones

  # The zone whose count stays in view: the one the collectible names, else the first.
  #
  # @return [Deck::Page::Zone]
  def counted_zone = @counted_zone ||= (answer && zone_of(answer.counted)) || zones.first

  # The zone a request names, else the counted one: any other value reads as none.
  #
  # @param key [String, nil] a zone key, as the address gives it
  # @return [Deck::Page::Zone]
  def zone_on_screen(key) = zone_of(key) || counted_zone

  # The counted zone's count. Only the deck's own collectible is counted (spec 173 AC-1.15).
  #
  # @return [Count]
  def count
    @count ||= begin
      rows = own_rows(counted_zone)
      target = counted_target
      Count.new(name: counted_zone.name, total: rows.sum(&:total), target: target&.count, bound: target&.bound,
        owned: rows.sum(&:owned), borrowed: rows.sum(&:borrowed), proxy: rows.sum(&:proxy))
    end
  end

  # The other targets whose zone the deck has, in the collectible's order.
  #
  # @return [Array<Other>]
  def others
    return [] unless answer

    answer.targets.reject { [ answer.counted, counted_zone.location.zone ].include?(it.zone_key) }.filter_map do |target|
      zone = zone_of(target.zone_key)
      Other.new(name: zone.name, total: own_rows(zone).sum(&:total), target: target.count) if zone
    end
  end

  # What the controls of one row do, judged on what this object read. The free copies and their finishes are each read once,
  # by the first row that needs them, so it adds at most two reads for a page, however many rows.
  #
  # @param zone [Deck::Page::Zone] a zone of {#zones}
  # @param row [Deck::Page::Row] a row of that zone
  # @return [Control]
  def control(zone, row)
    movable = (row.owned + row.proxy).positive?
    steps = movable && steps?(row)
    copies = steps ? free_copies.fetch(row.entry.id, []) : []
    reason = refusal_of_more(zone, row.entry, copies.first) if steps
    Control.new(targets: movable ? targets_from(zone) : [], steps:, fewer: steps, more: steps && reason.nil?, reason:,
      limit: (limits.limit(row.entry) if steps), free_place: copies.first&.location&.name,
      free_count: copies.select { it.location_id == copies.first.location_id }.sum(&:quantity), movable:)
  end

  private
    # The collectible's counted zone and targets, nil when it answers nothing.
    def answer
      return @answer if defined?(@answer)

      counts = zones.to_h { [ it.location.zone, own_rows(it).sum(&:total) ] }
      @answer = Catalog::DeckBuild.answer(deck.collectible_type, deck.format, counts)
    end

    def zone_of(key) = zones.find { it.location.zone == key }

    def own_rows(zone) = zone.groups.flat_map(&:rows).select { own?(it) }

    def own?(row) = row.entry.collectible_type == deck.collectible_type

    # None when the counted zone fell back to the first one (spec 173, Interface Contracts).
    def counted_target
      return unless answer && counted_zone.location.zone == answer.counted

      answer.targets.find { it.zone_key == answer.counted }
    end

    # From Considering to every other zone, from any other zone to Considering (spec 173 decision 1).
    def targets_from(zone)
      considering = Catalog::Formats::CONSIDERING
      return zones.reject { it.location.zone == considering } if zone.location.zone == considering

      zones.select { it.location.zone == considering }
    end

    # A row steps when its card may have more than one copy, or it already holds more than one (spec 173 decision 5).
    def steps?(row)
      return false unless answer && own?(row)

      limit = limits.limit(row.entry)
      limit.nil? || limit.count > 1 || row.total > 1
    end

    def limits = @limits ||= Catalog::DeckChecks.copy_limits(deck.collectible_type, deck.format, zones)

    # The first of these that holds: the card is at its limit, no copy of the printing is free, or the next one is stored
    # with a finish or condition no longer offered, which Add to deck refuses too (spec 173 AC-3.11).
    def refusal_of_more(zone, entry, next_copy)
      return :limit if at_limit?(zone, entry)
      return :no_copy unless next_copy

      :not_saveable unless saveable?(next_copy)
    end

    def at_limit?(zone, entry)
      limit = limits.limit(entry)
      !limit.nil? && limits.counts?(zone.location.zone) && limits.held(entry) >= limit.count
    end

    def saveable?(lot)
      (lot.finish.nil? || finishes.fetch(lot.catalog_entry_id, []).include?(lot.finish)) &&
        (lot.condition.nil? || vocabulary.conditions.key?(lot.condition))
    end

    # Asked only with an answer, so the type is registered.
    def vocabulary = Catalog.collecting_for(deck.collectible_type)

    def entry_ids = @entry_ids ||= zones.flat_map { own_rows(it) }.map { it.entry.id }.uniq

    def free_copies = @free_copies ||= Lot::FreeCopies.by_printing(account: @account, entry_ids:)

    # One statement for the page's printings; `finishes_for` would query for each with no extension record.
    def finishes = @finishes ||= vocabulary.finishes_by_entry(entry_ids)
end

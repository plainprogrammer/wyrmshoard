# What a deck page's Check deck answers (spec 079): the deck's size and copy limits judged by the collectible's own rules, and
# every card with copies, owned or borrowed, and proxies in one zone, which needs no rule and runs for every deck. Like
# `Catalog::DeckShape`, an optional answer on the collecting vocabulary (`Catalog.collecting_for`), so the core counts and
# words the results and never names a collectible, a format or a zone key but `Catalog::Formats::CONSIDERING`.
#
# An extension contract: a vocabulary that has rules for a format provides
# * `deck_rules(format_key)` returning {Rules}, or nil for a format it has no rules for (the deck's stored key, registered or not).
# * `Rules#sizes`: {SizeRule}s in the order they are shown. A rule holds the `zone_keys` it counts (the extension names them;
#   the core matches each to a zone row's key) and one of three shapes: `min` only, `max` only, or `min == max` (an exact
#   size); a range with two different bounds is not offered. The extension supplies no words.
# * `Rules#copies`: a {CopyRule} or nil. Its `zone_keys` are counted together; `limit_for` is called with one counted printing
#   (a `Catalog::Entry` whose `extension` may be nil) and returns a {Limit} (`count`, and a `reason` sentence part such as
#   "restricted to 1", or nil) or nil for a card that is never limited. For a printing with no extension record it returns
#   the format's ordinary limit. It reads loaded records only, never a query.
# The core counts copies by catalog identity over every counted printing and holds a card to the lowest number its printings
# answer; nil is above every number, so a card is unlimited only when every counted printing answers nil, and the reason is
# the one given with the lowest number (the first printing in page order on a tie). A card of another collectible than the
# deck's is left out of every check. A size or copy rule counts only the zones it names, and the core never counts
# Considering for one, even when a rule names its key (decision 3): such a rule still names it in a size line's subject.
# The copies-and-proxy check judges every zone, Considering included (decision 5). A borrowed copy counts for every check as
# an owned one does; the copies-and-proxy lines alone name the two apart, and say "owned" only while the deck has no borrowed
# copy (spec 142 AC-3.4).
# A vocabulary without `deck_rules`, a nil answer, a type no longer registered and a deck whose format is no longer registered
# have no size or copy rules.
# @see file:collection-and-lots.md
module Catalog::DeckChecks
  # One size rule: the zone keys it counts together and a minimum, a maximum, or both equal (an exact size).
  SizeRule = Data.define(:zone_keys, :min, :max)
  # A card's limit: the most copies a deck may hold, and an optional sentence part that says why ("restricted to 1").
  Limit = Data.define(:count, :reason)
  # The copy rule: the zone keys counted together and a callable from a loaded printing to a {Limit} or nil.
  CopyRule = Data.define(:zone_keys, :limit_for)
  # What a vocabulary answers for a format: its size rules and its copy rule (nil for none).
  Rules = Data.define(:sizes, :copies)
  # One line of a report: a status word (nil for a line that is no check), its sentence, and whether it is a finding.
  Line = Data.define(:status, :sentence, :fault)
  # The results of one check request, in the order they are shown.
  Report = Data.define(:lines) do
    # The number of findings.
    def faults = lines.count(&:fault)

    # The summary line: "3 findings", "1 finding" or "No findings".
    def summary = faults.zero? ? "No findings" : "#{faults} #{faults == 1 ? 'finding' : 'findings'}"
  end
  # A row of the deck's collectible with its zone and the zone's position in page order.
  # @api private
  Counted = Data.define(:zone, :position, :row)

  # The copy rule of one deck asked card by card, over the rows of a deck page: what build mode asks a row and Check deck
  # lists its findings from, so the two can't disagree (spec 173 FR-1). Reads loaded records only, never a query. Without
  # a copy rule no zone is counted, no card has a limit and none is held.
  class CopyLimits
    # The counted rows of each card, by catalog identity, in page order.
    #
    # @api private
    attr_reader :cards

    # @param deck_type [String] the deck's collectible type
    # @param rule [CopyRule, nil]
    # @param counted [Array<Counted>] every row of the deck's collectible; those outside the rule's zones are left out here
    # @api private
    def initialize(deck_type, rule, counted)
      @deck_type, @rule = deck_type, rule
      @cards = counted.select { counts?(it.zone.location.zone) }.group_by { it.row.entry.catalog_identity_id }
    end

    # Whether the copy rule counts the cards of a zone. Considering is never counted (spec 079 decision 3).
    #
    # @param zone_key [String]
    # @return [Boolean]
    def counts?(zone_key) = !@rule.nil? && Catalog::DeckChecks.names?(@rule, zone_key)

    # The most copies the deck may hold of this printing's card: the lowest limit its counted printings answer, or, for a
    # card with no counted printing, the answer of the given one.
    #
    # @param entry [Catalog::Entry] a printing, its `extension` loaded or nil
    # @return [Limit, nil] nil for a card that is never limited, one of another collectible than the deck's, and with no
    #   copy rule
    def limit(entry)
      return if @rule.nil? || entry.collectible_type != @deck_type

      held = @cards[entry.catalog_identity_id]
      printings = held ? held.map { it.row.entry }.uniq : [ entry ]
      printings.filter_map { @rule.limit_for.call(it) }.min_by(&:count) # `min_by` keeps the first in page order on a tie
    end

    # The copies of this printing's card in the counted zones, of any printing: owned, borrowed and proxy.
    #
    # @param entry [Catalog::Entry]
    # @return [Integer]
    def held(entry) = @cards.fetch(entry.catalog_identity_id, []).sum { it.row.total }
  end

  # The copy limits of a deck, by the collectible's own rules.
  #
  # @param deck_type [String] the deck's collectible type
  # @param format_key [String] the deck's stored format key, registered or not
  # @param zones [Array<Deck::Page::Zone>] `Deck::Page#zones`; read from memory, no statement runs
  # @return [CopyLimits] never nil, and never raises for an unregistered type or format
  def self.copy_limits(deck_type, format_key, zones)
    CopyLimits.new(deck_type, rules_for(deck_type, format_key)&.copies, counted_rows(deck_type, zones))
  end

  # The report for a deck.
  #
  # @param deck_type [String] the deck's collectible type
  # @param format_key [String] the deck's stored format key, registered or not
  # @param zones [Array<Deck::Page::Zone>] `Deck::Page#zones`; read from memory, no statement runs
  # @return [Report] never nil, and never raises for an unregistered type or format
  def self.report(deck_type, format_key, zones)
    counted = counted_rows(deck_type, zones)
    rules = rules_for(deck_type, format_key)
    lines = rules ? rule_lines(rules, deck_type, format_key, zones, counted) : [ no_rules_line(deck_type, format_key) ]
    Report.new(lines: lines + split_lines(counted))
  end

  # @api private
  def self.rules_for(deck_type, format_key)
    return unless Catalog.collecting.key?(deck_type)

    vocabulary = Catalog.collecting_for(deck_type)
    vocabulary.deck_rules(format_key) if vocabulary.respond_to?(:deck_rules)
  end
  private_class_method :rules_for

  # Every row of the deck's collectible with its zone's position; another collectible's rows are left out (decision 4).
  # @api private
  def self.counted_rows(deck_type, zones)
    zones.each_with_index.flat_map do |zone, position|
      zone.groups.flat_map(&:rows).select { it.entry.collectible_type == deck_type }.map { Counted.new(zone:, position:, row: it) }
    end
  end
  private_class_method :counted_rows

  # Whether a size or copy rule counts a zone: one the rule names, never Considering (decision 3), so a vocabulary that
  # lists Considering among a rule's zones still has none of its cards counted.
  # @api private
  def self.names?(rule, zone_key) = rule.zone_keys.include?(zone_key) && zone_key != Catalog::Formats::CONSIDERING

  # The rows a size rule counts.
  # @api private
  def self.in_zones(rule, counted) = counted.select { names?(rule, it.zone.location.zone) }
  private_class_method :in_zones

  # @api private
  def self.rule_lines(rules, deck_type, format_key, zones, counted)
    sizes = rules.sizes.map { size_line(it, deck_type, format_key, zones, counted) }
    sizes + (rules.copies ? copy_lines(CopyLimits.new(deck_type, rules.copies, counted)) : [])
  end
  private_class_method :rule_lines

  # The copy check (decisions 1, 3, 4): cards by catalog identity over the rule's zones, owned, borrowed and proxy; one finding per
  # card over its limit, ordered by the first zone that holds it, then its name, then its identity; or one pass line. Each
  # card is judged as {CopyLimits} answers for it.
  # @api private
  def self.copy_lines(limits)
    findings = limits.cards.filter_map do |identity_id, cards|
      entry = cards.first.row.entry
      copies = limits.held(entry)
      limit = limits.limit(entry)
      next if limit.nil? || copies <= limit.count

      [ cards.map(&:position).min, entry.name, identity_id, copies, limit ]
    end
    return [ Line.new(status: "Pass", sentence: "No card is over its limit.", fault: false) ] if findings.empty?

    findings.sort_by { it.first(3) }.map do |_position, name, _identity_id, copies, limit|
      Line.new(status: "Over the limit", sentence: "#{name}: #{counted_words(copies, 'copy')}; #{limit.reason || "the limit is #{limit.count}"}.", fault: true)
    end
  end
  private_class_method :copy_lines

  # One size result (decision 6). Zones are named in the rule's key order: by the zone row's shown name, else by the format's
  # registration, else by the key.
  # @api private
  def self.size_line(rule, deck_type, format_key, zones, counted)
    total = in_zones(rule, counted).sum { it.row.total }
    subject = rule.zone_keys.map { zone_name(it, deck_type, format_key, zones) }.join(" + ")
    status = if rule.min && total < rule.min then "Short" elsif rule.max && total > rule.max then "Over" else "Pass" end
    format_name = Catalog::Formats.name_for(deck_type, format_key)
    Line.new(status:, sentence: "#{subject}: #{counted_words(total, 'card')}; #{format_name} #{size_need(rule)}.", fault: status != "Pass")
  end
  private_class_method :size_line

  # The rule's requirement in words: "needs at least 60", "allows at most 15" or "needs exactly 100".
  # @api private
  def self.size_need(rule)
    return "needs exactly #{delimited(rule.min)}" if rule.min && rule.min == rule.max
    return "needs at least #{delimited(rule.min)}" if rule.min

    "allows at most #{delimited(rule.max)}"
  end
  private_class_method :size_need

  # @api private
  def self.zone_name(key, deck_type, format_key, zones)
    zones.find { it.location.zone == key }&.name || Catalog::Formats.zones_for(deck_type, format_key)&.find { it.key == key }&.name || key
  end
  private_class_method :zone_name

  # "1 card", "5 copies": the count with delimiters and the singular for one.
  # @api private
  def self.counted_words(number, word) = "#{delimited(number)} #{word.pluralize(number)}"
  private_class_method :counted_words

  # @api private
  def self.no_rules_line(deck_type, format_key)
    Line.new(status: nil, sentence: "#{Catalog::Formats.name_for(deck_type, format_key)} has no rules to check.", fault: false)
  end
  private_class_method :no_rules_line

  # A count with delimiters ("1,234"), as the deck page's heads and spec 069's panel write one.
  # @api private
  def self.delimited(number) = ActiveSupport::NumberHelper.number_to_delimited(number)
  private_class_method :delimited

  # The copies-and-proxy check (decision 5, spec 142 AC-3.4): each zone alone, any printing of the card; findings ordered by
  # the zone's position, then the card's name, then its identity; or one pass line. A card with no borrowed copy in the zone
  # is "Owned and proxy"; with some it is "Copies and proxy". The pass line speaks of copies while the deck has a borrowed one.
  # @api private
  def self.split_lines(counted)
    findings = counted.group_by { [ it.position, it.row.entry.catalog_identity_id ] }.filter_map do |(position, identity_id), cards|
      counts = %i[owned borrowed proxy].index_with { |kind| cards.sum { it.row.public_send(kind) } }
      next unless (counts[:owned] + counts[:borrowed]).positive? && counts[:proxy].positive?

      [ position, cards.first.row.entry.name, identity_id, cards.first.zone.name, counts ]
    end
    return [ split_pass_line(counted) ] if findings.empty?

    findings.sort_by { it.first(3) }.map { |_position, name, _identity_id, zone_name, counts| split_line(name, zone_name, counts) }
  end
  private_class_method :split_lines

  # @api private
  def self.split_pass_line(counted)
    what = counted.any? { it.row.borrowed.positive? } ? "copies" : "owned copies"
    Line.new(status: "Pass", sentence: "No card has both #{what} and proxies in one zone.", fault: false)
  end
  private_class_method :split_pass_line

  # "Lightning Bolt in Main: 1 owned, 2 borrowed, 1 proxy.", leaving out an owned or borrowed count of none.
  # @api private
  def self.split_line(name, zone_name, counts)
    status = counts[:borrowed].positive? ? "Copies and proxy" : "Owned and proxy"
    split = counts.filter_map { |kind, count| "#{delimited(count)} #{kind}" if count.positive? }.join(", ")
    Line.new(status:, sentence: "#{name} in #{zone_name}: #{split}.", fault: true)
  end
  private_class_method :split_line
end

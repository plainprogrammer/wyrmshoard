# Magic's targets for build mode (spec 173 FR-2, the extension side of `Catalog::DeckBuild`): Main is always the counted
# zone, and the sizes are the deck checks' own (`MTG::DeckRules`), so the count and Check deck agree.
# @see file:collection-and-lots.md
module MTG::DeckBuild
  # The zone whose count stays in view, whatever the format.
  COUNTED_ZONE = "main"

  # The counted zone and targets of one deck. Reads and writes nothing.
  #
  # A Commander deck's Main aims at 100 cards less the commanders held, taken as 1 while there is none (the one still to
  # come), never below 0. Its Commander zone aims at 1, and from two commanders shows its number alone, so partners don't
  # read "2 of 1" (spec 173 decision 6).
  #
  # @param format_key [String] the deck's stored format key
  # @param zone_counts [Hash{String => Integer}] the cards of each zone, as `Catalog::DeckBuild` says
  # @return [Catalog::DeckBuild::Answer] with no targets for casual and for a key with no rules
  def self.for(format_key, zone_counts)
    Catalog::DeckBuild::Answer.new(counted: COUNTED_ZONE, targets: targets(format_key, zone_counts))
  end

  # @api private
  def self.targets(format_key, zone_counts)
    if format_key == "commander"
      commander_targets(zone_counts.fetch("commander", 0))
    elsif MTG::DeckRules::CONSTRUCTED.include?(format_key)
      [ target(COUNTED_ZONE, MTG::DeckRules::MAIN_MINIMUM, :min), target("sideboard", MTG::DeckRules::SIDEBOARD_MAXIMUM, :max) ]
    else
      []
    end
  end
  private_class_method :targets

  # @api private
  def self.commander_targets(commanders)
    main = [ MTG::DeckRules::COMMANDER_SIZE - [ commanders, 1 ].max, 0 ].max
    [ target(COUNTED_ZONE, main, :exact), target("commander", (1 if commanders <= 1), :exact) ]
  end
  private_class_method :commander_targets

  # @api private
  def self.target(zone_key, count, bound) = Catalog::DeckBuild::Target.new(zone_key:, count:, bound:)
  private_class_method :target
end

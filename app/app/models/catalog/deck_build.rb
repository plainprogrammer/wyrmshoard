# What a deck's build page asks a collectible's vocabulary for (spec 173 FR-2): the zone whose count stays in view and the
# size each zone aims at. Like `Catalog::DeckShape`, an optional answer on the collecting vocabulary
# (`Catalog.collecting_for`), so the core counts and words the figures and never names a collectible, a format or a zone
# key but `Catalog::Formats::CONSIDERING`.
#
# An extension contract: a vocabulary that has targets provides `deck_build(format_key, zone_counts)` returning an
# {Answer}.
# * `format_key` is the deck's stored format key, a String, registered or not: a vocabulary answers for any key, with no
#   targets for one it has no rules for.
# * `zone_counts` is `{ zone key => cards }`: the cards each zone of the deck holds, owned, borrowed and proxy together,
#   of the deck's own collectible only. A zone that holds none may be absent, so a missing key reads as 0.
# * `Answer#counted` is the key of the zone the count in view is of.
# * `Answer#targets` holds one {Target} for each zone that has a figure to show, the counted zone's among them when it
#   has one, in the order they are shown; empty for none.
# * `Target#bound` says how `count` is read: `:exact` (short of it and past it are both said), `:min` (only short of it)
#   or `:max`. A nil `count` shows the zone's number alone.
# A vocabulary without `deck_build`, a type no longer registered, and an answer whose counted zone the deck doesn't have
# give the page the first zone's count with no target, and with no answer no row steps. Copy limits are not part of the
# answer: they come from `deck_rules` ({Catalog::DeckChecks}), so build mode and Check deck can't disagree.
# @see file:collection-and-lots.md
module Catalog::DeckBuild
  # One zone's figure: the zone's key, the number it aims at (nil for none) and how that number is read.
  Target = Data.define(:zone_key, :count, :bound)
  # What a vocabulary answers: the counted zone's key and the targets.
  Answer = Data.define(:counted, :targets)

  # The collectible's answer for one deck. Reads and writes nothing itself.
  #
  # @param deck_type [String] the deck's collectible type
  # @param format_key [String] the deck's stored format key, registered or not
  # @param zone_counts [Hash{String => Integer}] the cards of each zone, as the module's contract says
  # @return [Answer, nil] nil for an unregistered type or a vocabulary without `deck_build`
  def self.answer(deck_type, format_key, zone_counts)
    return unless Catalog.collecting.key?(deck_type)

    vocabulary = Catalog.collecting_for(deck_type)
    vocabulary.deck_build(format_key, zone_counts) if vocabulary.respond_to?(:deck_build)
  end
end

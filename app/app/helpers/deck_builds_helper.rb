# The words of a deck's build page (spec 173): the count block's lines, a row's lines and names, and the bar's. Each
# takes what `Deck::Build` read and runs no query.
module DeckBuildsHelper
  # How long after an action has changed the rows a pointer or touch press on another row is held back (spec 173
  # AC-2.16): long enough to cover a double tap (typically under 300ms), short enough that a deliberate next press isn't
  # lost.
  GUARD_MILLISECONDS = 500

  # A last-action sentence as the working collection reads it: in the household collection it says so before its full
  # stop (spec 173 AC-5.5).
  #
  # @param text [String] the sentence as the sitting keeps it, ending in a full stop
  # @return [String]
  def build_sentence(text) = "#{text.delete_suffix('.')}#{in_household_collection}."

  # Where cuts go, as the cuts line says it.
  #
  # @param location [Location, nil] the sitting's cuts place
  # @return [String]
  def cuts_place_words(location) = location ? location.name : "no location"

  # A card as a row's buttons name it, so that two printings differ: "name, SET · n".
  #
  # @param entry [Catalog::Entry] its set loaded
  # @return [String]
  def build_row_name(entry) = "#{entry.display_name}, #{deck_set_line(entry)}"

  # Why a row's "One more" is disabled, in words (spec 173 AC-3.7, AC-3.8, AC-3.12).
  #
  # @param control [Deck::Build::Control]
  # @param entry [Catalog::Entry] the row's printing, which the refusal of an unmovable copy names, its set loaded
  # @return [String, nil] nil while nothing disables it
  def build_reason(control, entry)
    case control.reason
    when :limit then limit_words(control.limit)
    when :no_copy then "No free copy of this printing to add."
    when :not_saveable then Deck::Addition.unmovable_message(entry)
    end
  end

  # Where the next copy comes from and the free copies of the printing there (spec 173 AC-3.9).
  #
  # @param control [Deck::Build::Control]
  # @return [String, nil] nil unless a copy can be added
  def build_free_line(control)
    return unless control.more

    from = control.free_place ? "in #{control.free_place}" : "with no location"
    "#{number_with_delimiter(control.free_count)} free #{from}"
  end

  # The split under the count: "51 owned · 2 borrowed · 11 proxy", a part of none left out (spec 173 AC-1.14).
  #
  # @param count [Deck::Build::Count]
  # @return [String] empty for a zone with no cards
  def build_split_line(count)
    { owned: count.owned, borrowed: count.borrowed, proxy: count.proxy }.filter_map do |kind, number|
      "#{number_with_delimiter(number)} #{kind}" if number.positive?
    end.join(" · ")
  end

  # The facts beside the split: the collectible's average, then what is left to go or how far over (spec 173 FR-2).
  #
  # @param count [Deck::Build::Count]
  # @param average [String, nil] the shape panel's average, nil for none
  # @return [String] empty with neither
  def build_count_facts(count, average)
    [ ("avg #{average}" if average), ("#{number_with_delimiter(count.to_go)} to go" if count.to_go),
      ("#{number_with_delimiter(count.over)} over" if count.over) ].compact.join(" · ")
  end

  # A zone's figure in its column's head, and another zone's line: "62 of 99", or the number alone with no target.
  #
  # @param total [Integer]
  # @param target [Integer, nil]
  # @return [String]
  def build_of_target(total, target)
    [ number_with_delimiter(total), ("of #{number_with_delimiter(target)}" if target) ].compact.join(" ")
  end

  private
    def limit_words(limit)
      return "At the limit: #{limit.reason}." if limit.reason

      "At the limit of #{number_with_delimiter(limit.count)} #{limit.count == 1 ? 'copy' : 'copies'}."
    end
end

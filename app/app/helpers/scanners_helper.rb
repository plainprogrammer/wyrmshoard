module ScannersHelper
  # The visually hidden tail of a band sentence, naming the centred card so the band's text changes with every swipe and is
  # announced each time (spec 088 decision 8): "Printing 2 of 14: Lightning Bolt, Double Masters 2022, 2X2 · 117." The more item
  # (index past the items) says what it offers instead. With a sitting's language the printing's own language ends the sentence
  # and a possible card's notes follow it, so that they are announced with the card (spec 163 decisions 6, 7), as is why a
  # printing has no add (#623).
  #
  # @param selection [Scanner::Selection]
  # @param index [Integer] the item's place in the row
  # @return [String]
  def selection_tail(selection, index)
    return "#{pluralize(selection.more, "more printing")}. Show 20 more." if index >= selection.items.size

    item = selection.items[index]
    entry = item.entry
    noun = selection.kind == :cards ? "Card" : "Printing"
    language = Scanner::Languages.of(entry.collectible_type).name(entry.language) if selection.language
    named = [ entry.display_name, entry.set.name, set_number(entry), language ].compact.join(", ")
    [ "#{noun} #{index + 1} of #{selection.total}: #{named}.", *item.sentences ].join(" ")
  end

  # "2 of 14 printings", "1 of 3 possible cards": the details block's position (spec 088, design decision 15).
  #
  # @param selection [Scanner::Selection]
  # @param index [Integer] the item's place in the row
  # @return [String]
  def selection_position(selection, index)
    noun = selection.kind == :cards ? "possible card" : "printing"
    "#{index + 1} of #{pluralize(selection.total, noun)}"
  end

  # The address of a selection frame's request (`GET /scanner/printings`) from a page of the working collection: it
  # carries that collection's kind, which the request is checked against (spec 123 decision 7). Needs a signed-in request.
  #
  # @param params [Hash] the card's query, from `Scanner::Selection#link_params` or `#printings_params`
  # @return [String]
  def selection_printings_path(params) = scanner_printings_path(params.merge(kind: Current.account.kind))

  # The URL path under which the page loads the OCR engine's files, versioned by the engine's version (`WyrmsHoard::OcrEngine::VERSION`).
  #
  # @return [String]
  # @see file:scanner.md
  def ocr_engine_path = "/ocr/#{WyrmsHoard::OcrEngine::VERSION}"

  def scanner_finish(printing, finish) = finish && Catalog.collecting_for(printing.collectible_type).finish_label(finish)

  # "NM": a lot's or a sitting's condition as its short label, from the vocabulary of the printing's own collectible (spec 042
  # decision 3); nil when none is set or the vocabulary doesn't list it. No query: the vocabulary is a constant.
  def scanner_condition(printing, condition) = condition && Catalog.collecting_for(printing.collectible_type).conditions[condition]&.last

  # "Tome Shredder (STX · 117, Foil, NM)": a scanner add's card, printing, finish and, when given, condition (spec 009 AC-1.3,
  # spec 042 decision 3). The Undo announcement and the accessible names call it without a condition (spec 042 decision 3).
  def scanner_copy(printing, finish, condition = nil)
    "#{printing.name} (#{[ set_number(printing), scanner_finish(printing, finish), scanner_condition(printing, condition) ].compact.join(", ")})"
  end

  # The sitting's choices as words, only those that are set, in the order condition, language, place: "Near mint",
  # "Japanese", "in Blue binder" (spec 042 decision 3, spec 163 decision 6).
  #
  # @param sitting [Scanner::Sitting]
  # @param conditions [Hash{String => Array(String, String)}] condition key => [ long label, short label ]
  # @param languages [Scanner::Languages, nil] the language's name is read from it; without it the code shows in capitals
  # @return [Array<String>]
  def sitting_choices(sitting, conditions, languages = nil)
    code = sitting.language
    language = languages&.name(code) || code.upcase if code
    [ sitting.condition && conditions.dig(sitting.condition, 0), language, ("in #{sitting.location.label}" if sitting.location) ].compact
  end

  # "Atraxa › Main · NM": the top bar's value, the sitting's place (a zone by its label) and its condition's short label, in spec
  # 082 decision 7's four forms ("Blue binder", "No location · NM", "No location"). The scale is the Hash the caller gives
  # (condition key => [ long label, short label ]); nil sitting reads as nothing set. When households show it starts with
  # the collection, "Household · " or "My collection · ", so that the ellipsis cuts the place and condition last (spec 123
  # decision 6): the scanner is a focused page with no switch bar.
  #
  # @param sitting [Scanner::Sitting, nil]
  # @param conditions [Hash{String => Array(String, String)}]
  # @return [String]
  def scanner_destination(sitting, conditions)
    short = sitting&.condition && conditions.dig(sitting.condition, 1)
    collection = (Current.account.shared? ? "Household" : "My collection") if Current.households_show?
    [ collection, sitting&.location&.label || "No location", short ].compact.join(" · ")
  end

  # "This sitting: 12 cards, Near mint, in Blue binder": the list sheet's title, today's heading (spec 009 AC-3.2), with no
  # sitting too ("This sitting: 0 cards", spec 082 decision 9).
  #
  # @param sitting [Scanner::Sitting, nil]
  # @param entries [Array] the kept entries
  # @param conditions [Hash{String => Array(String, String)}]
  # @param languages [Scanner::Languages, nil] as for {#sitting_choices}
  # @return [String]
  def sitting_title(sitting, entries, conditions, languages = nil)
    words = sitting ? sitting_choices(sitting, conditions, languages) : []
    "This sitting: #{pluralize(entries.size, "card")}#{", #{words.join(", ")}" if words.any?}"
  end

  # "Added Lightning Bolt MOM · 123, foil": the after-add line, which names no condition or place, since the top bar shows them
  # (spec 080 decision 11, spec 082 decision 12); a printing with no finish listed has none. A printing that is not in the
  # sitting's language ends with its own, ", English": the add takes the printing on its button, whatever the sitting has
  # become since (spec 163 decisions 6, 8).
  #
  # @param printing [Catalog::Entry]
  # @param finish [String, nil]
  # @param language [String, nil] the sitting's language
  # @return [String]
  def scanner_added(printing, finish, language = nil)
    label = scanner_finish(printing, finish)
    other = Scanner::Languages.of(printing.collectible_type).name(printing.language) if language && language != printing.language
    [ "Added #{printing.name} #{set_number(printing)}", label&.downcase, other ].compact.join(", ")
  end

  # The data of a redrawn sitting panel that puts keyboard focus back (spec 047 decision 3): nil on a page render, so nothing is
  # focused by it. `focus` is :set, :heading or :main (the main button, spec 082 decision 15; an add names :main, since its
  # button went with the result), a word of ours; the Stimulus controller reads it once.
  def sitting_focus_data(focus) = (focus ? { controller: "sitting-focus", sitting_focus_to_value: focus } : nil)
end

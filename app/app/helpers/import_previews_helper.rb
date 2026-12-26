# Spec 025: how the import preview writes a lot or a row, and its copy counts.
module ImportPreviewsHelper
  PRICE = /\A(0|[1-9][0-9]*)\.[0-9]{2}\z/

  # Set code and number, language, then whatever finish, condition and price it has: "DMR · 27 · EN · Foil · $12.50".
  # A price the file doesn't write in the format's form is shown as the file gives it.
  # From version 3 a lot in a location ends "in <location>" (spec 032 AC-10.9). The price is in `currency`, a
  # WyrmsHoard::Currency::Unit: the account's for a held lot, the file's for a file's row (spec 038 decision 8).
  # Each value is cut first (`ExportFormat::Rules.listed`), as in the two lines below (spec 147 AC-1.7).
  #
  # @param price_paid [String, nil] the price as the format writes it, or as the file gives it
  # @param currency [WyrmsHoard::Currency::Unit]
  # @param location [String, nil] the place's label
  # @param borrowed [String, nil] "Borrowed by Sam", for a borrowed lot
  # @return [String]
  def import_lot_line(set_code:, collector_number:, language:, finish:, condition:, price_paid:, currency:, location: nil, borrowed: nil)
    set_code, collector_number, language, finish, condition, price_paid, location, borrowed =
      cut(set_code, collector_number, language, finish, condition, price_paid, location, borrowed)
    price = price_paid&.match?(PRICE) ? number_to_currency(price_paid, unit: currency.symbol) : price_paid
    [ [ set_code&.upcase, collector_number ].compact.join(" · ").presence, language&.upcase, finish&.humanize, condition&.humanize, price,
      ("in #{location}" if location), borrowed ].compact.join(" · ")
  end

  # Set code and number, language, finish and place of a proxy as the preview writes it: "MH2 · 138 · EN · Foil · in Izzet Tempo › Main".
  # Takes the keywords a proxy's `described` gives, a held proxy's and a file row's alike (spec 068 AC-7.6, AC-7.7).
  #
  # @param place [String, nil] "Deck › Zone"
  # @return [String]
  def import_proxy_line(set_code:, collector_number:, language:, finish:, place:)
    set_code, collector_number, language, finish, place = cut(set_code, collector_number, language, finish, place)
    [ [ set_code&.upcase, collector_number ].compact.join(" · ").presence, language&.upcase, finish&.humanize, ("in #{place}" if place) ].compact.join(" · ")
  end

  # What a wish asks for, as the preview writes it: "Any printing · Foil" or "MH2 · 138 · EN · Any finish" (spec 116 AC-2.2,
  # AC-2.5). Takes the keywords a wish's `described` gives, a held wish's and a file row's alike.
  #
  # @param any_printing [Boolean] whether any printing will do; a file row with a malformed or missing entry has neither it
  #   nor a set, number or language
  # @param any_finish [Boolean] whether it takes any finish; a file row whose finish isn't text has neither it nor a finish
  # @return [String]
  def import_wish_line(set_code:, collector_number:, language:, finish:, any_finish:, any_printing:)
    set_code, collector_number, language, finish = cut(set_code, collector_number, language, finish)
    named = any_printing ? "Any printing" : [ set_code&.upcase, collector_number, language&.upcase ].compact.join(" · ").presence
    [ named, any_finish ? "Any finish" : finish&.humanize ].compact.join(" · ")
  end

  # Whose collection the file holds, said before anything is written (spec 123 decision 13): a household's file is
  # introduced by its household's name, and a file whose kind isn't the working collection's says which one applying it
  # replaces. A person's file is called "a person's" there, since it need not be the reader's own.
  #
  # @param import [CollectionImport] a file that wasn't refused
  # @param account [Account] the working collection, the one applying would replace
  # @return [String, nil] nil for a person's file going to the person's own collection, the only case outside a household
  def import_whose_file(import, account)
    household = import.household_name
    return ("This file holds a person's collection. Applying it replaces the household collection." if account.shared?) unless household

    [ "This file holds a household collection, “#{household}”.", ("Applying it replaces your collection." if account.personal?) ].compact.join(" ")
  end

  def import_copies(count) = pluralize(number_with_delimiter(count), "copy")

  # "6 copies become 9", "1 copy becomes 2".
  def import_change(tally) = "#{import_copies(tally.copies)} #{tally.copies == 1 ? "becomes" : "become"} #{number_with_delimiter(tally.copies_after)}"

  # What an apply removes, in words: "3 lots (12 copies), 2 locations and 1 deck" (spec 028 decision 6, spec 029 decision 11,
  # spec 062 AC-7.6, spec 068 AC-7.9, spec 116 AC-3.3): "3 lots (12 copies), 2 locations, 1 deck, 4 proxies and 2 wishes". The lots
  # include those in a deck's zones.
  def import_removals(import)
    plan = import.plan
    parts = []
    parts << "#{pluralize(number_with_delimiter(plan.removed_lots.size), "lot")} (#{import_copies(import.removed.copies)})" if plan.removed_lots.any?
    parts.concat(import_removed_places_and_decks(plan))
    parts.to_sentence(last_word_connector: " and ")
  end

  # The counts in the checkbox's label: "1 lot", "3 lots and 2 locations", "3 lots, 2 locations, 1 deck, 4 proxies and 2 wishes".
  def import_removed_counts(plan)
    parts = []
    parts << pluralize(number_with_delimiter(plan.removed_lots.size), "lot") if plan.removed_lots.any?
    parts.concat(import_removed_places_and_decks(plan))
    parts.to_sentence(last_word_connector: " and ")
  end

  # "Elves: First format → Second format": a format-changed deck by the names its formats are shown by, each prefixed by its
  # collectible's heading when the two formats belong to different collectibles (spec 062 AC-7.1).
  def import_format_change(change)
    held = change.held
    prefix = held.collectible_type != change.collectible_type
    "#{held.name}: #{import_format_name(held.collectible_type, held.format, prefix)} → #{import_format_name(change.collectible_type, change.format, prefix)}"
  end

  # What the page says of the decks for a file that says nothing of them (version 1 to 3): they stay, and so do the copies in
  # them unless a lot of one is among the lots the file's rows don't name, which applying removes (spec 062 AC-7.4). The view
  # adds the proxies' sentence (spec 068 AC-7.8).
  def import_decks_stay(plan)
    lots = plan.removed_zone_lots.size
    note = "This file was written before decks existed, so #{by_collection("your decks", "the household collection's decks")} would stay"
    lots.positive? ? "#{note}, but the copies in them (#{pluralize(number_with_delimiter(lots), "lot")}) would be removed." : "#{note}."
  end

  private
    def cut(*values) = values.map { ExportFormat::Rules.listed(it) }

    def import_removed_places_and_decks(plan)
      parts = []
      parts << pluralize(number_with_delimiter(plan.locations.removed.size), "location") if plan.locations.removes?
      parts << pluralize(number_with_delimiter(plan.decks.removed.size), "deck") if plan.decks.removes?
      parts << pluralize(number_with_delimiter(plan.proxies.removed.size), "proxy") if plan.proxies.removes?
      parts << pluralize(number_with_delimiter(plan.wishes.removed.size), "wish") if plan.wishes.removes?
      parts
    end

    def import_format_name(type, key, with_category)
      name = Catalog::Formats.name_for(type, key)
      with_category ? "#{Catalog::Formats.category_name(type)} #{name}" : name
    end
end

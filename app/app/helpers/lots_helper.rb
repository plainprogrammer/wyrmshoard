module LotsHelper
  def lot_error_messages(form, field)
    form.errors.where(field).map { |error| error.message.match?(/\A[A-Z]/) ? error.message : error.full_message }
  end

  # A lot's finish (spec 004 AC-8.5): a special finish as the one badge, any other as muted text, "—" if unspecified.
  def lot_finish(lot)
    return "—" unless lot.finish

    label = lot.vocabulary.finish_label(lot.finish)
    lot.vocabulary.special_finishes.include?(lot.finish) ? render("catalog/entries/finish_badge", label:) : tag.span(label, class: "is-muted")
  end

  # Where a lot is kept, for a table cell (spec 032 Story 4): its place's name, "Deck › Zone" for a zone (spec 062 decision 6),
  # or "No location". The lot's list preloads `location: :parent`, so a zone costs no query per lot.
  def lot_place(lot) = lot.place_label || "No location"

  # Names a row's actions menu; a split leaves two rows of one printing and condition, so the place tells them apart. A lent
  # lot's place says who has it ("…, Borrowed by Sam") and takes no "in" (spec 142 AC-4.1).
  #
  # @param lot [Lot] its entry, the entry's set and its location loaded, or a query for each
  # @return [String]
  def lot_actions_label(lot)
    place = if lot.borrowed? then ", #{lot.place_label}"
    else lot.location ? " in #{lot.place_label}" : ", no location"
    end
    "Actions for #{set_number(lot.entry)} #{lot_condition(lot)}#{place}"
  end

  # A lot's condition by its short name, for a table cell or a row's second line; "—" if unspecified.
  #
  # @param lot [Lot] its entry loaded, or one query for it
  # @return [String]
  def lot_condition(lot) = lot.condition ? condition_words(lot).last : "—"

  # In the signed-in account's currency (spec 038 decision 8).
  def lot_price(lot) = lot.price_paid ? number_to_currency(lot.price_paid, unit: Current.account.currency_unit.symbol) : "—"

  # Names a lot for assistive technology: "Lightning Bolt M10 · 146 Foil NM" (spec 006 AC-2.5).
  #
  # @param lot [Lot] its entry and the entry's set loaded, or a query for each
  # @return [String]
  def lot_label(lot)
    vocabulary = lot.vocabulary
    [ lot.entry.name, set_number(lot.entry), (vocabulary.finish_label(lot.finish) if lot.finish),
      (condition_words(lot).last if lot.condition) ].compact.join(" ")
  end

  # A lot in a list that has no table around it (the refusal page): the phone line plus the price paid, the one value that
  # tells two lots of a printing, finish and condition apart (spec 032 P1).
  def lot_line(lot) = [ lot_summary(lot), (lot_price(lot) if lot.price_paid_cents) ].compact.join(" · ")

  # The phone line under a row's name (spec 006 AC-2.8): set · number, finish, condition, language.
  #
  # @param lot [Lot] its entry and the entry's set loaded, or a query for each
  # @return [String]
  def lot_summary(lot)
    [ set_number(lot.entry), (lot.vocabulary.finish_label(lot.finish) if lot.finish),
      (condition_words(lot).last if lot.condition), lot.entry.language.upcase ].compact.join(" · ")
  end

  # The line under a table row's name: the phone line, then the row's market price when it has one, then, when the account has
  # locations (or a lot in a zone), the lot's place last, as "Deck › Zone"; an unplaced lot adds nothing (spec 033 AC-2.2, spec
  # 062 AC-5.4). The price goes before the place so the place stays last (spec 101 decision 8); a row with no reading adds
  # nothing, so its line is what it was before prices. A twin's price carries its tag in the line too: the Market cell, which
  # would say whose price it is, is hidden on a phone, so the line is the only place a phone says it (spec 101 decision 5).
  #
  # @param lot [Lot]
  # @param places [Boolean] whether the table shows the place
  # @param reading [Prices::Reading, nil] the row's price, from the page's `Prices::Reader`
  # @return [String]
  def lot_row_summary(lot, places:, reading: nil) = [ lot_summary(lot), ([ market_price(reading), market_price_twin_tag(reading) ].compact.join(" ") if reading), (lot.place_label if places) ].compact.join(" · ")

  private
    # A lot's condition as its collectible's vocabulary names it, long and short; the humanised key for one the vocabulary
    # no longer lists, so that its pages still draw (spec 139 AC-3.10).
    def condition_words(lot) = lot.vocabulary.conditions.fetch(lot.condition) { [ lot.condition.humanize, lot.condition.humanize ] }
end

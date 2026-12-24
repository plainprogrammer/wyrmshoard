# The words the wish pages write a wish in (spec 110 decisions 5 and 6; `WishRow`). Each reads the wish's `entry`, `set` and
# `identity`, so a list preloads them.
module WishesHelper
  # The printing and finish a wish asks for, as its row and its removal page say it: "Any printing · Any finish" or
  # "C21 · 263 · Foil", with the "Retired" tag after the set and number of a retired printing.
  #
  # @param wish [Wish]
  # @return [ActiveSupport::SafeBuffer]
  def wish_printing_line(wish)
    entry = wish.entry
    printing = entry ? [ set_number(entry), (tag.span("Retired", class: "c-tag") if entry.retired?) ] : [ "Any printing" ]
    safe_join([ *printing, wish_finish_label(wish) || "Any finish" ].compact, " · ")
  end

  # The name of a row's "…" menu: one card can be wished twice, so it carries the printing and the finish too.
  #
  # @param wish [Wish]
  # @param name [String] the card name the row shows (`Wish#card_name`)
  # @return [String] "Actions for Sol Ring, C21 · 263 · Foil"
  def wish_menu_label(wish, name)
    printing = wish.entry ? "#{set_number(wish.entry)} · " : "any printing, "
    "Actions for #{name}, #{printing}#{wish_finish_label(wish) || "any finish"}"
  end

  # The Got it form's read-only Printing value (spec 117 decision 3): set and number, with the language when it isn't
  # English, and the "Retired" tag on a retired printing. Reads the printing's `set`.
  #
  # @param entry [Catalog::Entry]
  # @return [ActiveSupport::SafeBuffer]
  def wish_got_printing(entry)
    safe_join([ tag.span(deck_set_line(entry), class: "is-data"), (tag.span("Retired", class: "c-tag") if entry.retired?) ].compact, " · ")
  end

  # How many printings Got it's chooser lists, beside the card's name (spec 117 AC-2.1).
  #
  # @param wish [Wish] a wish for any printing
  # @param total [Integer] over all pages, the set filter applied
  # @return [String] "14 in Foil" for a wish that names a finish, else "1 printing" or "14 printings"
  def wish_choices_count(wish, total)
    finish = wish_finish_label(wish)
    finish ? "#{number_with_delimiter(total)} in #{finish}" : pluralize(number_with_delimiter(total), "printing")
  end

  # What Got it's chooser says when the wish has no printing to list (spec 117 AC-2.5).
  #
  # @param wish [Wish]
  # @return [String]
  def wish_no_printing_sentence(wish)
    finish = wish_finish_label(wish)
    finish ? "No printing of this card can be added in #{finish}. Edit the wish to change its finish." : "No printing of this card can be added."
  end

  # A price the collector would pay, in the signed-in account's currency (needs `Current.account`). Nothing is converted
  # when the currency changes (spec 110 Data Model).
  #
  # @param cents [Integer]
  # @return [String] "$4.00"
  def wish_price(cents) = number_to_currency(BigDecimal(cents) / 100, unit: Current.account.currency_unit.symbol)

  private
    def wish_finish_label(wish) = wish.finish && Catalog.collecting_for(wish.identity.collectible_type).finish_label(wish.finish)
end

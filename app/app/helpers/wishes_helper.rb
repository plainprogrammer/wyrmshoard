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

  # A price the collector would pay, in the signed-in account's currency (needs `Current.account`). Nothing is converted
  # when the currency changes (spec 110 Data Model).
  #
  # @param cents [Integer]
  # @return [String] "$4.00"
  def wish_price(cents) = number_to_currency(BigDecimal(cents) / 100, unit: Current.account.currency_unit.symbol)

  private
    def wish_finish_label(wish) = wish.finish && Catalog.collecting_for(wish.identity.collectible_type).finish_label(wish.finish)
end

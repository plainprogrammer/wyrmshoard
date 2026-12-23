# Writes the market price a page shows from the values `Prices::Reader` prepared (spec 101 decisions 3, 4 and 7). It runs no
# statement and reads nothing but its arguments, the clock and `collector?`; it never converts a price and never writes an
# amount with the symbol of a currency it isn't in. The markup is `MarketPrice` (`docs/design-system/components/MarketPrice.md`).
#
# The helper and the price views name no collectible, source or marketplace: a source's own words arrive in the reading and
# the note (`spec/price_source_core_spec.rb`).
#
# @see file:prices.md
module MarketPriceHelper
  # One price as written on a page: "$1.42", or "$1.42 USD" when it is in another currency than the one asked for, so the
  # code says what the symbol alone could not (spec 101 decision 4).
  #
  # @param reading [Prices::Reading]
  # @return [String]
  def market_price(reading)
    symbol = WyrmsHoard::Currency::SYMBOLS[reading.currency]
    amount = number_to_currency(BigDecimal(reading.cents) / 100, unit: symbol || "#{reading.currency} ")
    reading.fallback? && symbol ? "#{amount} #{reading.currency}" : amount
  end

  # The source line of a page: "<series label> via <source name> · as of <date>". The name links to the source's address,
  # with `rel="noopener"`, only when the address is an https one; a source with none, or another scheme, is plain text
  # (spec 101 decision 3). The address was checked when read and is checked again here, since it is rendered as a link.
  #
  # @param note [Prices::Reader::Note]
  # @return [ActiveSupport::SafeBuffer]
  def market_price_source_line(note)
    name = https_address?(note.source_url) ? link_to(note.source_name, note.source_url, rel: "noopener") : note.source_name
    safe_join([ "#{note.label} via ", name, " · as of #{market_price_date(note.as_of)}" ])
  end

  # A date as a page writes it: "Nov 12" in the current year (UTC), "Nov 12, 2025" in another.
  #
  # @param date [Date]
  # @return [String]
  def market_price_date(date) = date.year == Time.now.utc.year ? date.strftime("%b %-d") : date.strftime("%b %-d, %Y")

  # The sentence that says a price is in another currency than the one asked for, or nil when it isn't. A collector is told
  # their own currency isn't converted to; a visitor has no account currency, so the clause is left out (spec 101 decision 4).
  #
  # @param note [Prices::Reader::Note]
  # @return [String, nil]
  def market_price_currency_sentence(note)
    return if note.currency == note.asked_currency

    shown = "Shown in #{WyrmsHoard::Currency::NAMES.fetch(note.currency, note.currency)}"
    collector? ? "#{shown}; not converted to #{note.asked_currency}." : "#{shown}."
  end

  # The tag that says a price is another printing's: "English printing", the reference language's name from the source's
  # own declaration (spec 101 decision 5). Nil for a printing's own price.
  #
  # @param reading [Prices::Reading]
  # @return [String, nil]
  def market_price_twin_tag(reading) = ("#{reading.twin_name} printing" if reading.twin)

  private
    def https_address?(address)
      uri = URI.parse(address.to_s)
      uri.is_a?(URI::HTTPS) && uri.host.present?
    rescue URI::InvalidURIError
      false
    end
end

module WyrmsHoard
  # Currencies price paid can be shown in (spec 004 FR-6): an account's own (accounts.currency) and the default a new
  # account starts with (spec 038). Amounts are stored in minor units and always shown with two decimals.
  module Currency
    # A supported currency: its ISO 4217 +code+ and the +symbol+ that prefixes an amount (some symbols carry a trailing
    # space, as in "kr ").
    Unit = Data.define(:code, :symbol)

    SYMBOLS = {
      "USD" => "$", "CAD" => "CA$", "AUD" => "A$", "NZD" => "NZ$", "EUR" => "€", "GBP" => "£", "CHF" => "CHF ",
      "SEK" => "kr ", "NOK" => "kr ", "DKK" => "kr ", "PLN" => "zł ", "CZK" => "Kč ", "JPY" => "¥", "CNY" => "CN¥",
      "KRW" => "₩", "SGD" => "S$", "HKD" => "HK$", "BRL" => "R$", "MXN" => "MX$", "ZAR" => "R "
    }.freeze

    # The English plural name of each supported currency, for a page that shows a price in one currency while the account
    # uses another ("Shown in US dollars; not converted to GBP.", spec 101 decision 4). Kept equal to SYMBOLS by a spec.
    NAMES = {
      "USD" => "US dollars", "CAD" => "Canadian dollars", "AUD" => "Australian dollars", "NZD" => "New Zealand dollars",
      "EUR" => "euros", "GBP" => "pounds sterling", "CHF" => "Swiss francs", "SEK" => "Swedish kronor",
      "NOK" => "Norwegian kroner", "DKK" => "Danish kroner", "PLN" => "Polish zlotys", "CZK" => "Czech koruny",
      "JPY" => "Japanese yen", "CNY" => "Chinese yuan", "KRW" => "South Korean won", "SGD" => "Singapore dollars",
      "HKD" => "Hong Kong dollars", "BRL" => "Brazilian reais", "MXN" => "Mexican pesos", "ZAR" => "South African rand"
    }.freeze

    # +setting+ names where the code came from, for the error: the environment variable at boot, or an account's column.
    def self.fetch!(code, setting: "WYRMS_HOARD_CURRENCY")
      normalized = code.to_s.strip.upcase
      symbol = SYMBOLS.fetch(normalized) do
        raise ArgumentError, "#{setting} #{code.inspect} is not supported; use one of #{SYMBOLS.keys.join(', ')}"
      end
      Unit.new(code: normalized, symbol:)
    end
  end
end

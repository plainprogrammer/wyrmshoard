# Reads the market prices a page shows, in the currency the viewer sees them in (spec 101 decision 4). A controller whose page
# shows prices includes it and calls `read_prices` with the page's `[entry, finish]` pairs before it renders, so a view
# only looks readings up (`Prices::Reader`).
module PriceViewing
  extend ActiveSupport::Concern

  private
    # The currency prices are shown in: the signed-in account's own, else what a new account on the instance would start with,
    # so an anonymous visitor of an open catalog sees the instance's default (spec 101 decision 4). The one place a request
    # chooses a price currency; the reader itself never reads `Current.account`.
    #
    # @return [String] an ISO 4217 code, one of `WyrmsHoard::Currency::SYMBOLS`'
    def price_currency = Current.account&.currency || Account.default_currency_code

    # Loads the readings of a page's pairs in a bounded number of statements (`Prices::Reader.read`).
    #
    # @param wants [Enumerable<Array(Catalog::Entry, String, nil)>] the page's entry and finish pairs
    # @return [Prices::Reader]
    def read_prices(wants) = Prices::Reader.read(wants, currency: price_currency)
end

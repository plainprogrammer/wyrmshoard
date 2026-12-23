# Loads the market prices of the card page's printing, for the page and for the quick add's refused re-render, which shows
# the same page (spec 101 decision 1, AC-1.8). The including controller has set `@entry` and `@overview`.
module CardPrices
  extend ActiveSupport::Concern
  include PriceViewing

  private
    # Reads the printing's price for each of the finishes it lists, in the collectible's finish order (spec 101 decision 2), and
    # sets what the price block renders: `@prices`, a `Prices::Reader`, and `@price_finishes`, the `[key, label]` pairs of those
    # finishes. A printing that lists no finish is still passed once with no finish, so the reader can tell a page whose type has
    # no price source (no block) from a printing with nothing to price ("No market price for this printing.").
    #
    # The entry's set is loaded first when it isn't, so a twin the reader finds shares it and the page's "Price of the English
    # printing" line costs no statement of its own (the quick add finds the entry without its set).
    #
    # @return [Prices::Reader] the reader, which `@prices` holds; at most five statements (`Prices::Reader.read`)
    def prepare_card_prices
      ActiveRecord::Associations::Preloader.new(records: [ @entry ], associations: :set).call unless @entry.association(:set).loaded?
      vocabulary = @overview.vocabulary
      @price_finishes = vocabulary.finishes_for(@entry).map { |finish| [ finish, vocabulary.finish_label(finish) ] }
      @prices = read_prices(@price_finishes.empty? ? [ [ @entry, nil ] ] : @price_finishes.map { |finish, _label| [ @entry, finish ] })
    end
end

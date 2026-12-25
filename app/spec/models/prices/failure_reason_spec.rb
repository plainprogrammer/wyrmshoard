require "rails_helper"

# Spec 132 "Failure sentences" (AC-2.1, AC-2.2): one example per row of the table.
RSpec.describe Prices::FailureReason, type: :model do
  def sentence(error, collectible_type = "widgets") = described_class.sentence(error, collectible_type)

  let(:damaged) { "The file is cut short or damaged, so it couldn't be read to the end." }

  # Through a real refresh, so a change to the guard's message is caught.
  it "cuts the ceiling guard's real message after its first sentence", :aggregate_failures, price_history: :full do
    use_widget_sources(records: [ widget_quote("w-1", 100) ])
    seed_price(widget_entry("w-1"), 100)
    seed_price(widget_entry("w-2"), 200)
    expect { Prices::Refresh.new("fake_source").call }.to raise_error(Prices::Refresh::GuardError)

    percent = (Prices::Refresh::MAX_REMOVED_SHARE * 100).to_i
    expect(sentence(PriceRefreshRun.sole.error))
      .to eq("1 of 2 current prices are missing from the file, more than the #{percent} percent a day may lose, so nothing was removed.")
  end

  it "shows the whole message of the guard that found no quote" do
    error = "Prices::Refresh::GuardError: the file yielded no valid quotes (3 malformed), so nothing was written or removed"

    expect(sentence(error)).to eq("The file yielded no valid quotes (3 malformed), so nothing was written or removed.")
  end

  it "words a damaged file, whatever its Zlib class", :aggregate_failures do
    expect(sentence("Zlib::GzipFile::Error: unexpected end of file")).to eq(damaged)
    expect(sentence("Zlib::DataError: invalid stored block lengths")).to eq(damaged)
    expect(sentence("Zlib::BufError: buffer error")).to eq(damaged)
  end

  it "words each configuration and file error", :aggregate_failures do
    expect(sentence("Catalog::Sources::ConfigurationError: unknown language"))
      .to eq("A setting for the card data source isn't accepted. The technical detail names it.")
    expect(sentence("Prices::Sources::ConfigurationError: WidgetPrices key is missing"))
      .to eq("The price source is set up wrongly in this version of the app.")
    expect(sentence("Prices::Sources::IntegrityError: no date in the name")).to eq("The source's file couldn't be understood.")
  end

  it "uses the catalog page's sentences for the errors they share", :aggregate_failures do
    %w[Catalog::Sources::TransientError Catalog::Sources::RateLimitedError Catalog::Sources::IntegrityError
       ActiveRecord::StatementTimeout SQLite3::BusyException].each do |error|
      expect(sentence("#{error}: it said so", "mtg")).to eq(Catalog::FailureReason::REASONS.fetch(error))
    end
    expect(sentence("MTG::Art::Decoder::Error: not found", "mtg"))
      .to eq(MTG::Scryfall::Source.failure_reasons.fetch("MTG::Art::Decoder::Error"))
  end

  # An exception raised with "" is stored as "<class>: ", which must not be read back as free text.
  it "names no class for an error that had no message", :aggregate_failures do
    expect(sentence("Catalog::Sources::TransientError: ", "mtg"))
      .to eq(Catalog::FailureReason::REASONS.fetch("Catalog::Sources::TransientError"))
    expect(sentence("RuntimeError: ", "mtg")).to eq(Catalog::FailureReason::GENERIC)
  end

  it "says an unexpected error stopped it otherwise", :aggregate_failures do
    [ "NoMethodError: undefined method", nil, "", "something odd happened" ].each do |error|
      expect(sentence(error, "mtg")).to eq(Catalog::FailureReason::GENERIC)
    end
  end

  it "puts no constant name in any sentence", :aggregate_failures do
    errors = [ "Prices::Refresh::GuardError: nothing was removed. Raise Prices::Refresh::MAX_REMOVED_SHARE.",
               "Zlib::DataError: x", "Catalog::Sources::ConfigurationError: x", "Prices::Sources::ConfigurationError: x",
               "Prices::Sources::IntegrityError: x", "Catalog::Sources::TransientError: x", "interrupted", "NoMethodError: x" ]

    errors.each { |error| expect(sentence(error, "mtg")).not_to include("::") }
  end

  it "words an interrupted run" do
    expect(sentence("interrupted")).to eq("Interrupted before it finished.")
  end
end

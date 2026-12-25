require "rails_helper"

# Spec 085 decision 12, AC-4.1: the core of prices names no collectible, source or marketplace, comments included.
# Substring matching, not a word, so scryfall_id and MTGPrinting are caught too (issue #209).
RSpec.describe "the price source contract is core", type: :model do
  let(:matcher) { /mtg|magic|scryfall|tcgplayer|cardmarket/i }
  # Spec 101 decision 8: the helper and the price views are core too, so a source's words reach a page only through the reading.
  # The two collection views name no collectible today and stay in the list so a later edit that does is caught.
  # Spec 124 FR-4: the wish list's price object reads through the reader, and its partial writes what it read, so both are held to
  # the same rule.
  let(:price_display_files) do
    %w[app/helpers/market_price_helper.rb app/views/catalog/entries/_price.html.erb app/views/collections/_price_note.html.erb
       app/views/collections/_table.html.erb app/views/collections/_lot_cells.html.erb app/models/wish/market_prices.rb
       app/views/wishes/_prices.html.erb]
  end
  # Spec 132 FR-1: the price log's page is core too, so a source's name reaches it only from its stored row.
  let(:price_log_files) do
    %w[app/controllers/admin/price_refreshes_controller.rb app/helpers/price_refreshes_helper.rb
       app/views/admin/price_refreshes/index.html.erb app/views/admin/price_refreshes/_run.html.erb]
  end
  # A write of the price source registry: an assignment to it or to a key, plain or conditional, a merge or a store.
  let(:registration) { /Prices\.sources\s*(?:\[[^\]]*\]\s*(?:\|\||&&)?=(?!=)|(?:\|\||&&)?=(?!=)|\.(?:merge!|store\b|update\b))/ }
  let(:core_files) do
    %w[app/models/prices.rb app/models/prices/**/*.rb app/models/price_source.rb app/models/price_series.rb app/models/current_price.rb app/models/price_change.rb app/models/price_refresh_run.rb app/jobs/prices/**/*.rb
       config/initializers/price_history.rb]
      .concat(price_display_files, price_log_files)
      .flat_map { |pattern| Rails.root.glob(pattern) }
  end

  it "names no collectible, source or marketplace in the files it adds", :aggregate_failures do
    expect(core_files).not_to be_empty
    expect(core_files.select { |file| file.read.match?(matcher) }.map { |file| file.relative_path_from(Rails.root).to_s }).to be_empty
  end

  it "covers the helper and the price partials, so a source's name can't slip into a page's markup (spec 101 decision 8)" do
    covered = core_files.map { |file| file.relative_path_from(Rails.root).to_s }

    expect(covered).to include(*price_display_files)
  end

  it "covers the price history level's files, its initializer among them (spec 119 AC-6.6)" do
    covered = core_files.map { |file| file.relative_path_from(Rails.root).to_s }

    expect(covered).to include("app/models/prices/history_level.rb", "app/models/prices/history_catch_up.rb", "app/models/prices/tracked_printings.rb",
                               "app/models/prices/twins.rb", "config/initializers/price_history.rb")
  end

  # Everything that could register a source.
  def sources_code = Rails.root.glob("{app,config,lib}/**/*.{rb,rake,erb}").map(&:read).join("\n")

  # One write of the registry, and that write one literal key. So a second line, a literal or a merge of two keys, and a
  # loop over names all fail; a write through another name for the registry is not seen.
  def registers_one_source?(code)
    code.scan(registration).size == 1 && code.match?(/Prices\.sources\[\s*"[a-z0-9_]+"\s*\]\s*=(?!=)/)
  end

  it "covers the price log's files" do
    covered = core_files.map { |file| file.relative_path_from(Rails.root).to_s }

    expect(covered).to include(*price_log_files)
  end

  # Spec 132 AC-1.9. It reads the code, not the registry, so a source an example adds doesn't count.
  it "keeps to one registered price source, or the price log needs a choice of source" do
    writers = Rails.root.glob("{app,config,lib}/**/*.{rb,rake,erb}").select { it.read.match?(registration) }
                   .map { it.relative_path_from(Rails.root).to_s }

    expect(registers_one_source?(sources_code)).to be(true),
      "the price log page needs a choice of source: register one source, by one key (the registry is written in #{writers})"
  end

  it "has a registration guard that a second source fails, however it is written", :aggregate_failures do
    one = %(Prices.sources["first"] = "First")
    seconds = [ %(#{one}\nPrices.sources["second"] = "Second"), %(#{one}\nPrices.sources["second"] ||= "Second"),
                %(Prices.sources = { "first" => "First", "second" => "Second" }), %(Prices.sources.merge!("first" => "First", "second" => "Second")),
                %(%w[first second].each { Prices.sources[it] = it.classify }), %(Prices.sources ||= { "first" => "First", "second" => "Second" }) ]

    expect(registers_one_source?(one)).to be(true)
    seconds.each { expect(registers_one_source?(it)).to be(false), "passes: #{it}" }
  end

  it "has a matcher that flags a name, so the guard can fail" do
    samples = [ "a Scryfall file", "Magic cards", "an MTG type", "TCGplayer", "Cardmarket", "scryfall_id", "MTGPrinting" ]

    expect(samples.reject { |text| text.match?(matcher) }).to be_empty
  end
end

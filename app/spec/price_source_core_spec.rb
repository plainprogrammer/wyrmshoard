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
  # An assignment or a merge into the price source registry, in any of the ways Ruby writes one.
  let(:registration) { /Prices\.sources\s*(\[[^\]]*\]\s*=(?!=)|=(?!=)|\.(merge!|store\b|update\b))/ }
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

  it "covers the price log's files" do
    covered = core_files.map { |file| file.relative_path_from(Rails.root).to_s }

    expect(covered).to include(*price_log_files)
  end

  # Spec 132 AC-1.9. It reads the code, not the registry, so a source an example adds doesn't count.
  it "keeps to one registered price source, or the price log needs a choice of source" do
    registered = Rails.root.glob("{app,config,lib}/**/*.{rb,rake,erb}").flat_map do |file|
      [ file.relative_path_from(Rails.root).to_s ] * file.read.scan(registration).size
    end

    expect(registered.size).to eq(1), "the price log page needs a choice of source: price sources are registered in #{registered}"
  end

  it "has a matcher that flags a name, so the guard can fail" do
    samples = [ "a Scryfall file", "Magic cards", "an MTG type", "TCGplayer", "Cardmarket", "scryfall_id", "MTGPrinting" ]

    expect(samples.reject { |text| text.match?(matcher) }).to be_empty
  end
end

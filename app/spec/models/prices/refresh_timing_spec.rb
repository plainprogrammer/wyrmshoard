require "rails_helper"

# A day's file at realistic size (spec 089 AC-5.6), at each price history level (spec 119 AC-6.7): 110,000 English cards
# and 1,000 Japanese ones, about 300,000 quotes, entries in the test database. At tracked, 10,000 printings are owned,
# 1,000 of them the Japanese ones, each with an English twin nobody owns. A measurement, not a gate: it prints what each
# run recorded about itself (spec 111), and the lines are kept in verification.md.
RSpec.describe "the daily price refresh's time", :timing, price_history: :full, type: :model do
  let(:count) { 110_000 }
  let(:japanese_count) { 1_000 }
  let(:owned_english_count) { 9_000 }
  # Both strides (11 and 109) are coprime with the six classes a day's changes move through, so about a sixth of the owned
  # printings and of the twins change each day, as of the whole catalog. No twin is owned too.
  let(:japanese_numbers) { Array.new(japanese_count) { it * 109 } }
  let(:owned_english) { (0.step(count - 1, 11).to_a - japanese_numbers).first(owned_english_count) }

  def usd(number, shift) = format("%.2f", 1 + (number / 100.0) + shift)
  def eur(number) = format("%.2f", 1 + (number / 120.0))

  # The day's file: a sixth of the English cards moves in USD each day after the first, and stays where it moved. A
  # Japanese card carries its twin's EUR and nothing else, as the source's file does (ruling 41).
  def card_lines(days)
    english = Array.new(count) do |index|
      shift = (index % 6) < days ? 0.5 : 0
      scryfall_card("id" => "card-#{index}", "prices" => { "usd" => usd(index, shift), "usd_foil" => (index.even? ? format("%.2f", 2 + (index / 100.0)) : nil), "eur" => eur(index) })
    end
    english + japanese_numbers.map { scryfall_card("id" => "card-ja-#{it}", "lang" => "ja", "prices" => { "eur" => eur(it) }) }
  end

  def create_entries
    set = create(:catalog_set, collectible_type: "mtg")
    identity = create(:catalog_identity, collectible_type: "mtg")
    now = Time.current
    printings = Array.new(count) { [ "card-#{it}", it, "en" ] } + japanese_numbers.map { [ "card-ja-#{it}", it, "ja" ] }
    printings.each_slice(1_000) do |slice| # one statement per 1,000: a single one would pass SQLite's statement size
      Catalog::Entry.insert_all(slice.map do |external_key, number, language|
        { collectible_type: "mtg", external_key:, catalog_set_id: set.id, catalog_identity_id: identity.id, number: number.to_s, language:,
          name: "Card #{number}", kind: "card", content_digest: "d", created_at: now, updated_at: now }
      end)
    end
  end

  # One lot of each owned printing, in one account.
  def own_printings
    keys = owned_english.map { "card-#{it}" } + japanese_numbers.map { "card-ja-#{it}" }
    account_id = create(:user).account.id
    lot_key = Lot.key_for(nil, nil, nil, nil)
    now = Time.current
    keys.each_slice(1_000) do |slice|
      ids = Catalog::Entry.where(collectible_type: "mtg", external_key: slice).pluck(:id)
      Lot.insert_all(ids.map { { account_id:, catalog_entry_id: it, quantity: 1, lot_key:, created_at: now, updated_at: now } })
    end
  end

  # The file of `days` after the first, applied.
  def refresh_day(days)
    stub_scryfall(cards: card_lines(days), type: "all_cards", stamp: "202611#{13 + days}100623")
    Prices::Refresh.new("scryfall").call
  end

  it "records a run at each level", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one measured scenario
    # An instance that owns Japanese cards reads Japanese, and the test environment's variable isn't to be relied on.
    allow(Catalog).to receive(:source_for).with("mtg").and_return(MTG::Scryfall::Source.new(env: { "WYRMS_HOARD_MTG_LANGUAGES" => "ja" }))
    create_entries

    first = refresh_day(0)
    full = refresh_day(1)
    own_printings
    # Tracked before off: every history row still agrees, so this is a typical day and not one that repairs a pause.
    change_price_history(:tracked)
    tracked = refresh_day(2)
    change_price_history(:off)
    off = refresh_day(3)

    runs = { "first run at full" => first, "typical day at full" => full, "typical day at tracked" => tracked, "typical day at off" => off }
    # rubocop:disable RSpec/Output -- the measurement is the point of this example
    runs.each do |name, run|
      figures = [ *PriceRefreshRun::COUNTS, *PriceRefreshRun::MEASUREMENTS, :history_level, *PriceRefreshRun::HISTORY ].map(&:to_s)
      puts "price refresh, #{name}: #{run.attributes.slice(*figures).inspect}"
    end
    # rubocop:enable RSpec/Output
    expect(runs.values.map(&:status)).to all(eq("finished"))
    expect(runs.values.map(&:history_level)).to eq(%w[full full tracked off])
    expect([ full, tracked, off ].map(&:repriced)).to all(be > 0)
    expect(tracked.tracked_printings).to eq(owned_english_count + (2 * japanese_count))
    # the changed USD prices of the owned English printings and of the twins: about a sixth of them, not all or none
    expect(tracked.history_rows).to be_within(100).of((owned_english_count + japanese_count) / 6)
    expect(off.history_rows).to eq(0)
    expect(runs.values.map(&:processing_seconds)).to all(be > 0)
  ensure
    FileUtils.rm_rf(Rails.configuration.x.catalog_download_dir)
  end
end

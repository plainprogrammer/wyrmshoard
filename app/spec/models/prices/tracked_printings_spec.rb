require "rails_helper"

# Spec 119 decisions 6 and 8, FR-3: the printings whose history the tracked level records, and what may be read of lots
# to know them. What the refresh writes for the set is in the refresh's specs.
RSpec.describe Prices::TrackedPrintings, type: :model do
  let(:set) { create(:catalog_set) }

  def entry(number, language: "en") = create(:catalog_entry, set:, number:, language:)

  # Widgets whose first source prices other languages through English.
  def use_widgets_with_a_reference_language
    use_widget_sources(languages: %w[en ja]).define_singleton_method(:reference_language) { Prices::Sources::Language.new(code: "en", name: "English") }
  end

  it "includes each owned printing once, whoever owns it", :aggregate_failures do
    owned = entry("1")
    create_list(:lot, 2, entry: owned)

    expect(Lot.distinct.count(:account_id)).to eq(2)
    expect(described_class::PARTS.fetch(:owned).call("mtg")).to eq([ owned.id ])
    expect(described_class.ids("mtg")).to eq(Set[owned.id])
  end

  it "leaves out an unowned printing, a proxy and another type's lot" do
    owned = entry("1")
    entry("2")
    create(:lot, entry: owned)
    create(:deck_proxy)
    create(:lot, entry: widget_entry("w-1"))

    expect(described_class.ids("mtg")).to eq(Set[owned.id])
  end

  it "includes a lot in a deck zone" do
    owned = create(:mtg_printing).entry
    deck = create(:deck)
    create(:lot, account: deck.account, entry: owned, location: deck.zone("main"))

    expect(described_class.ids("mtg")).to eq(Set[owned.id])
  end

  it "adds the twin of an owned printing of another language" do
    use_widgets_with_a_reference_language
    japanese, english, alone = [ %w[5 ja], %w[5 en], %w[6 ja] ].map { |number, language| widget_entry("w-#{number}-#{language}", set:, number:, language:) }
    widget_entry("w-7-ja", set:, number: "7", language: "ja") # unowned, and so is its twin
    widget_entry("w-7-en", set:, number: "7", language: "en")
    [ japanese, alone ].each { create(:lot, entry: it) }

    expect(described_class.ids("widgets")).to eq(Set[japanese.id, english.id, alone.id])
  end

  it "takes a second part and its twins" do
    english = entry("5")
    japanese = entry("5", language: "ja")
    stub_const("Prices::TrackedPrintings::PARTS", described_class::PARTS.merge(wished: ->(_) { [ japanese.id ] }))

    expect(described_class.ids("mtg")).to eq(Set[japanese.id, english.id])
  end

  it "looks the twins up in slices of the refresh's batch size", :aggregate_failures do
    pairs = %w[1 2 3].map { |number| [ entry(number, language: "ja"), entry(number) ] }
    pairs.each { |japanese, _english| create(:lot, entry: japanese) }
    stub_const("Prices::Refresh::BATCH_SIZE", 2)
    allow(Prices::Twins).to receive(:find).and_call_original

    expect(described_class.ids("mtg")).to eq(pairs.flatten.map(&:id).to_set)
    expect(Prices::Twins).to have_received(:find).twice
  end

  # A thousand ids, the size of a slice: with few, SQLite picks the primary key whatever the statement says.
  it "reads the twin members by their primary key, so a slice doesn't read the whole catalog", :aggregate_failures do
    use_widgets_with_a_reference_language
    stub_const("Prices::TrackedPrintings::PARTS", { many: ->(_) { (1..1_000).to_a } })
    lookups = []
    callback = ->(*, payload) { lookups << payload.slice(:sql, :binds) if payload[:sql].match?(/\ASELECT .+"catalog_entries"\."id" IN /) }

    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { described_class.ids("widgets") }
    plans = lookups.map { Catalog::Entry.lease_connection.select_rows("EXPLAIN QUERY PLAN #{it[:sql]}", "plan", it[:binds]).map(&:last) }

    expect(lookups).not_to be_empty
    expect(plans).to all(contain_exactly(start_with("SEARCH catalog_entries USING INTEGER PRIMARY KEY")))
  end

  it "reads only catalog_entry_id of lots, with no account", :aggregate_failures do
    owned = [ entry("1"), entry("2", language: "ja") ]
    owned.each { create(:lot, entry: it) }
    recorder = StatementRecorder.new

    found = ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { described_class.ids("mtg") }
    on_lots = recorder.statements.map(&:sql).grep(/\blots\b/)

    expect(found).to eq(owned.map(&:id).to_set)
    expect(Current.account).to be_nil
    expect(on_lots.sole).to start_with('SELECT DISTINCT "lots"."catalog_entry_id" FROM "lots"')
    expect(on_lots.sole.scan(/"lots"\.(?:"\w+"|\*)/).uniq).to eq([ '"lots"."catalog_entry_id"' ])
  end

  it "only the refresh refers to the tracked set", :aggregate_failures do
    own, refresh = %w[app/models/prices/tracked_printings.rb app/models/prices/refresh.rb]
    referring = Dir[Rails.root.join("app/**/*.{rb,erb}").to_s].select { File.read(it).include?("TrackedPrintings") }
      .map { Pathname(it).relative_path_from(Rails.root).to_s }

    expect(referring).to include(own)
    expect(referring - [ own, refresh ]).to eq([])
  end
end

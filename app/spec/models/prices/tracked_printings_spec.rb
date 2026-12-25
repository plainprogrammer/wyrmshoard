require "rails_helper"

# Spec 119 decisions 6 and 8, FR-3, and spec 125: the printings whose history the tracked level records, and what may be
# read of lots and wishes to know them. What the refresh writes for the set is in the refresh's specs.
RSpec.describe Prices::TrackedPrintings, type: :model do
  let(:set) { create(:catalog_set) }

  def entry(number, *traits, language: "en", **) = create(:catalog_entry, *traits, set:, number:, language:, **)
  def wished_ids(type = "mtg") = described_class::PARTS.fetch(:wished).call(type)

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

  it "includes the printing a wish names, once, whoever wishes (spec 125 AC-1.1)", :aggregate_failures do
    wished = entry("1")
    entry("2")
    create_list(:wish, 2, entry: wished)

    expect(Wish.distinct.count(:account_id)).to eq(2)
    expect(wished_ids).to eq([ wished.id ])
    expect(described_class.ids("mtg")).to eq(Set[wished.id])
  end

  it "covers every searchable printing of a card wished in any printing, and no other (spec 125 AC-1.2)", :aggregate_failures do
    identity = create(:catalog_identity)
    english = entry("1", identity:)
    japanese = entry("2", identity:, language: "ja")
    entry("3", :retired, identity:)
    entry("4", identity:, kind: "token")
    entry("5")
    create_list(:wish, 2, identity:)

    expect(wished_ids).to contain_exactly(english.id, japanese.id)
    expect(described_class.ids("mtg")).to eq(Set[english.id, japanese.id])
  end

  it "doesn't narrow an any-printing wish by its finish (spec 125 AC-1.3)" do
    printing = create(:mtg_printing, finishes: %w[nonfoil]).entry
    create(:wish, identity: printing.identity, finish: "foil")

    expect(described_class.ids("mtg")).to eq(Set[printing.id])
  end

  it "keeps a retired printing that a wish names (spec 125 AC-1.4)" do
    retired = entry("1", :retired)
    create(:wish, entry: retired)

    expect(described_class.ids("mtg")).to eq(Set[retired.id])
  end

  it "adds the twin of a wished printing of another language (spec 125 AC-1.5)" do
    english = entry("5")
    japanese = entry("5", language: "ja")
    create(:wish, entry: japanese)

    expect(described_class.ids("mtg")).to eq(Set[japanese.id, english.id])
  end

  # The price a collector is shown can come from a retired twin, which the any-printing expansion itself leaves out.
  it "adds a retired twin of a printing an any-printing wish covers (spec 125 AC-1.5)", :aggregate_failures do
    identity = create(:catalog_identity)
    japanese = entry("6", identity:, language: "ja")
    retired_twin = entry("6", :retired, identity:)
    create(:wish, identity:)

    expect(wished_ids).to eq([ japanese.id ])
    expect(described_class.ids("mtg")).to eq(Set[japanese.id, retired_twin.id])
  end

  it "leaves out the wishes for another type's cards (spec 125 AC-1.6)", :aggregate_failures do
    named = widget_entry("w-1", set:)
    any = widget_entry("w-2", set:, identity: create(:catalog_identity, collectible_type: "widgets"))
    create(:wish, entry: named)
    create(:wish, identity: any.identity)

    expect(described_class.ids("mtg")).to eq(Set[])
    expect(described_class.ids("widgets")).to eq(Set[named.id, any.id])
  end

  it "takes a further part and its twins" do
    english = entry("5")
    japanese = entry("5", language: "ja")
    stub_const("Prices::TrackedPrintings::PARTS", described_class::PARTS.merge(extra: ->(_) { [ japanese.id ] }))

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

  it "reads only the printing and the card of wishes, in two statements, with no account (spec 125 AC-3.1)", :aggregate_failures do
    named = [ entry("1"), entry("2") ]
    cards = [ entry("3"), entry("4") ]
    named.each { create(:wish, entry: it) }
    cards.each { create(:wish, identity: it.identity) }
    recorder = StatementRecorder.new

    found = ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { described_class.ids("mtg") }
    on_wishes = recorder.statements.map(&:sql).grep(/\bwishes\b/)

    expect(found).to eq([ *named, *cards ].map(&:id).to_set)
    expect(Wish.distinct.count(:account_id)).to eq(4)
    expect(Current.account).to be_nil
    expect(on_wishes.size).to eq(2)
    expect(on_wishes.join(" ").scan(/"wishes"\.(?:"\w+"|\*)/).uniq).to contain_exactly('"wishes"."catalog_entry_id"', '"wishes"."catalog_identity_id"')
  end

  it "only the refresh refers to the tracked set", :aggregate_failures do
    own, refresh = %w[app/models/prices/tracked_printings.rb app/models/prices/refresh.rb]
    referring = Dir[Rails.root.join("app/**/*.{rb,erb}").to_s].select { File.read(it).include?("TrackedPrintings") }
      .map { Pathname(it).relative_path_from(Rails.root).to_s }

    expect(referring).to include(own)
    expect(referring - [ own, refresh ]).to eq([])
  end
end

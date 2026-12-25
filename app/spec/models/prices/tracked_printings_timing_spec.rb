require "rails_helper"

# What a wish for any printing of a card with very many printings costs the tracked set (spec 125 AC-4.1): 224 sets whose
# collector numbers 1 to 500 are filled in English, among them one card's 892 printings (786 English, 106 in one other
# language only), and 3,099 translations of them in four more: 3,991 in all, Scryfall's count for a basic land on
# 2026-12-24. A measurement, not a gate: it prints what the read took and loaded, and the plan of the statement that
# finds the card's printings. The figures are kept in verification.md and prices.md.
RSpec.describe "the tracked set's time for a wish for any printing", :timing, type: :model do
  let(:set_count) { 224 }
  let(:numbers_per_set) { 500 }

  # [set index, collector number] of each of the card's 892 printings: spread over every set, no number twice in a set.
  def places
    taken = Array.new(set_count) { Set.new }
    Array.new(892) do |index|
      set = index % set_count
      number = 1 + ((index * 7) % 454)
      number += 1 until taken[set].add?(number)
      [ set, number ]
    end
  end

  def row(set_id, identity_id, number, language)
    now = Time.current
    { collectible_type: "mtg", external_key: "#{set_id}-#{number}-#{language}", catalog_set_id: set_id, catalog_identity_id: identity_id,
      number: number.to_s, language:, name: "Card #{number}", kind: "card", content_digest: "d", created_at: now, updated_at: now }
  end

  # The card's printings and their translations, then every number of every set the card doesn't have, of another card.
  def create_catalog(card, other)
    sets = Array.new(set_count) { create(:catalog_set).id }
    printed = places
    rows = printed.each_with_index.map { |(set, number), index| row(sets[set], card.id, number, index < 786 ? "en" : "es") }
    printed.first(786).each_with_index do |(set, number), index|
      %w[ja de fr it].first(index < 741 ? 4 : 3).each { rows << row(sets[set], card.id, number, it) }
    end
    taken = printed.group_by(&:first).transform_values { |pairs| pairs.to_set(&:last) }
    sets.each_with_index do |set_id, set|
      (1..numbers_per_set).each { rows << row(set_id, other.id, it, "en") unless taken[set].include?(it) }
    end
    rows.each_slice(1_000) { Catalog::Entry.insert_all(it) } # one statement per 1,000: a single one would pass SQLite's statement size
  end

  # Reads the tracked set, and keeps the event of the statement that finds the printings of the cards wished for.
  def measured_read
    finds = []
    loads = []
    count = ->(event) { loads << event.payload[:record_count] if event.payload[:class_name] == "Catalog::Entry" }
    keep = ->(event) { finds << event if event.payload[:sql].start_with?('SELECT "catalog_entries"."id" FROM') }
    found = nil
    seconds = nil

    ActiveSupport::Notifications.subscribed(count, "instantiation.active_record") do
      ActiveSupport::Notifications.subscribed(keep, "sql.active_record") do
        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        found = Prices::TrackedPrintings.ids("mtg")
        seconds = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
      end
    end
    [ found, seconds, finds.sole, loads ]
  end

  it "records the read for a card with 3,991 printings" do # rubocop:disable RSpec/ExampleLength -- one measured scenario
    card, other = create_list(:catalog_identity, 2)
    create_catalog(card, other)
    _, _, unwished, _ = measured_read
    create(:wish, identity: card)

    found, seconds, find, loads = measured_read
    plan = Catalog::Entry.lease_connection.select_rows("EXPLAIN QUERY PLAN #{find.payload[:sql]}", "plan", find.payload[:binds]).map(&:last)

    # rubocop:disable RSpec/Output -- the measurement is the point of this example
    puts "tracked set, a wish for any printing: #{found.size} printings of #{Catalog::Entry.count} in #{seconds.round(3)} s"
    puts "  finding the card's printings: #{find.duration.round(1)} ms, plan #{plan.inspect}"
    puts "  the same statement with no wish: #{unwished.duration.round(1)} ms"
    puts "  printing records loaded: #{loads.sum}, at most #{loads.max} in one lookup"
    # rubocop:enable RSpec/Output
    expect(found.size).to eq(3_991)
  end
end

require "rails_helper"

# Spec 116 NFR Performance: the earlier import bars hold with 10,000 wishes added to the file of spec 062 AC-8.10 (50,000 lots over
# 300 places, 100 decks and their 300 zones, names of 60 CJK characters): preview under 30 s and 500 MB, apply under 30 s and 500 MB
# with the write transaction under 4 s, export under 10 s. Half the wishes name a printing and half any printing, and each
# any-printing one has a card of its own, so no two wishes share an identity; each carries a price and a note. The harness is the
# one of spec/requests/collection_import_deck_timing_spec.rb: run with SCANNER_TIMING=1, the numbers go in verification.md, the
# times and the write transaction are asserted, and memory is reported and flagged against its bar, not asserted. A missed time
# bar goes to the maintainer (spec 028 decision 3); the bar isn't retuned here.
# A bar missed on a loaded machine is no measurement, not a miss (spec/support/timing_load.rb, #553).
RSpec.describe "Import and export timing with wishes", :timing, type: :request do
  include TimingLoad

  let(:user) { create(:user) }
  let(:lots) { 50_000 }
  let(:wishes) { 10_000 }
  let(:places) { 300 }
  let(:decks) { 100 }

  def rss_mb = (`ps -o rss= -p #{Process.pid}`.to_i / 1024.0)

  # Runs the block and returns its seconds, the resident set's growth and its peak growth in MB, and the longest transaction
  # (seconds) that finished while it ran: the apply's write transaction.
  def measured
    GC.start
    base = rss_mb
    peak = base
    longest = 0.0
    sampler = Thread.new do
      loop do
        peak = [ peak, rss_mb ].max
        sleep 0.05
      end
    end
    transaction = ->(_name, start, finish, *) { longest = [ longest, finish - start ].max }
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    ActiveSupport::Notifications.subscribed(transaction, "transaction.active_record") { yield }
    seconds = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    sampler.kill
    { seconds:, growth: rss_mb - base, peak: [ peak, rss_mb ].max - base, transaction: longest }
  end

  def name_of(prefix, index) = (prefix * (60 - 4)) + format("%04d", index)

  # The cards of the any-printing wishes: card i has printing i alone; every other printing shares one card.
  def seed_cards(now)
    (1..(wishes / 2)).each_slice(1_000) do |slice|
      Catalog::Identity.insert_all(slice.map do |i|
        { collectible_type: "mtg", external_key: "wish-card-#{i}", name: "Card #{i}", content_digest: "d", created_at: now, updated_at: now }
      end)
    end
    Catalog::Identity.where("external_key LIKE 'wish-card-%'").pluck(:external_key, :id).to_h { |key, id| [ key.delete_prefix("wish-card-").to_i, id ] }
  end

  def seed_catalog
    set = create(:catalog_set, code: "bulk")
    shared = create(:catalog_identity, external_key: "shared-card").id
    now = Time.current
    cards = seed_cards(now)
    (1..lots).each_slice(1_000) do |slice|
      entries = slice.map do |i|
        { collectible_type: "mtg", external_key: "bulk-#{i}", catalog_set_id: set.id, catalog_identity_id: cards.fetch(i, shared), number: i.to_s, language: "en",
          name: "Card #{i}", kind: "card", content_digest: "d", created_at: now, updated_at: now }
      end
      Catalog::Entry.insert_all(entries)
    end
    Catalog::Entry.where(catalog_set_id: set.id).pluck(:id).each_slice(1_000) do |slice|
      MTG::Printing.insert_all(slice.map do |entry_id|
        { catalog_entry_id: entry_id, rarity: "common", finishes: %w[nonfoil foil], layout: "normal", scryfall_uri: "https://example.test/#{entry_id}",
          faces: [], created_at: now, updated_at: now }
      end)
    end
  end

  def entry_of(index)
    { "collectible_type" => "mtg", "source_id" => "bulk-#{index}", "name" => "Card #{index}", "set_code" => "bulk", "collector_number" => index.to_s, "language" => "en" }
  end

  # The first half any-printing wishes, for cards 1 on; the second half printing wishes, for the printings after those.
  def wish_rows(quantity:)
    (1..wishes).map do |i|
      any = i <= wishes / 2
      card = any ? { "collectible_type" => "mtg", "source_id" => "wish-card-#{i}", "name" => "Card #{i}" } : { "collectible_type" => "mtg", "source_id" => "shared-card", "name" => "Card #{i}" }
      { "identity" => card, "entry" => (entry_of(i) unless any), "finish" => [ "nonfoil", "foil", nil ][i % 3], "quantity" => quantity, "max_price" => "12.50",
        "note" => name_of("欲", i), "added_at" => "2026-10-01T10:00:00Z", "changed_at" => "2026-10-01T10:00:00Z" }
    end
  end

  # A version 5 file: the places and the decks (Modern, three zones each), every lot in one of the 600 places and zones, and the wishes.
  def build_file(quantity:)
    place_names = Array.new(places) { |i| name_of("箱", i) }
    deck_names = Array.new(decks) { |i| name_of("棚", i) }
    zone_keys = %w[main sideboard considering]
    spots = place_names + deck_names.flat_map { |deck| zone_keys.map { |key| { "deck" => deck, "zone" => key } } }
    rows = (1..lots).map do |i|
      { "entry" => entry_of(i), "quantity" => quantity, "finish" => "nonfoil", "condition" => nil, "price_paid" => nil,
        "added_at" => "2026-10-01T10:00:00Z", "changed_at" => "2026-10-01T10:00:00Z", "location" => spots[i % spots.size] }
    end
    { "format" => "collector-export", "format_version" => 5, "exported_at" => "2026-10-15T09:00:00Z",
      "profile" => { "name" => user.name, "email_address" => user.email_address, "collection_view" => "grid" }, "currency" => "USD",
      "locations" => place_names.map { |name| { "name" => name } },
      "decks" => deck_names.map { |name| { "name" => name, "collectible_type" => "mtg", "format" => "modern" } }, "proxies" => [], "lots" => rows,
      "wishes" => wish_rows(quantity:) }
  end

  # Prints one measurement, marking a memory peak over the bar it is measured against.
  def report(label, numbers, memory_bar:)
    flag = numbers[:peak] < memory_bar ? "" : "  MEMORY BAR (#{memory_bar} MB) MISSED"
    RSpec.configuration.reporter.message format("%-34s %7.2f s  +%4.0f MB (peak +%4.0f MB)  write transaction %5.2f s  %s%s", label, numbers[:seconds],
      numbers[:growth], numbers[:peak], numbers[:transaction], note_load, flag)
  end

  it "previews and applies 50,000 lots and 10,000 wishes within the bars", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- a measured scenario: seed, preview, apply, export, change
    seed_catalog
    sign_in_as(user)
    bytes = JSON.generate(build_file(quantity: 1))
    RSpec.configuration.reporter.message "file: #{(bytes.bytesize / 1_000_000.0).round(1)} MB, #{lots} lots, #{wishes} wishes, #{places} places, #{decks} decks, #{decks * 3} zones, #{note_load}"

    preview = measured { post collection_import_preview_path, params: { export_file: import_upload_file(bytes) } }
    report("preview into an empty account", preview, memory_bar: 500)
    expect(response).to have_http_status(:ok)
    fingerprint = user.account.reload.import_upload.fingerprint
    apply = measured { post collection_import_path, params: { fingerprint: } }
    report("apply into an empty account", apply, memory_bar: 500)
    expect(response).to have_http_status(:see_other)
    expect([ user.account.lots.count, user.account.decks.count, user.account.wishes.where(catalog_entry_id: nil).count, user.account.wishes.count ])
      .to eq([ lots, decks, wishes / 2, wishes ])

    export = measured { get collection_export_path }
    report("export of 50,000 lots and wishes", export, memory_bar: 300)
    RSpec.configuration.reporter.message "export: #{(response.body.bytesize / 1_000_000.0).round(1)} MB"
    expect(JSON.parse(response.body).values_at("lots", "wishes").map(&:size)).to eq([ lots, wishes ])

    changed = JSON.generate(build_file(quantity: 2)) # every lot and wish changes: the heaviest apply
    again = measured { post collection_import_preview_path, params: { export_file: import_upload_file(changed) } }
    report("preview of everything changed", again, memory_bar: 500)
    second_apply = measured { post collection_import_path, params: { fingerprint: user.account.reload.import_upload.fingerprint } }
    report("apply of everything changed", second_apply, memory_bar: 500)
    expect(response).to have_http_status(:see_other)
    expect([ user.account.lots.where(quantity: 2).count, user.account.wishes.where(quantity: 2).count ]).to eq([ lots, wishes ])

    expect_time_bars([
      [ "preview", preview[:seconds], 30 ],
      [ "preview of the changed file", again[:seconds], 30 ],
      [ "apply", apply[:seconds], 30 ],
      [ "apply, write transaction", apply[:transaction], 4 ],
      [ "apply of the changed file", second_apply[:seconds], 30 ],
      [ "apply of the changed file, write transaction", second_apply[:transaction], 4 ],
      [ "export", export[:seconds], 10 ]
    ])
  end
end

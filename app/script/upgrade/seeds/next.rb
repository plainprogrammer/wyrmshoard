# Seed for the release not yet cut (spec 031 decision 4). Run by `bin/rails runner -` on a fresh instance of the image built
# from the code under test (AC-2.6) and, once a release step has renamed this file to a version, in that release's image.
# It fills every table of main (seed_exceptions.yml lists none under `next`). The last line it prints is what the harness reads.
password = "upgrade-password-1234"
marker = "upgrade-marker"
now = Time.current

sets = %w[ups upt].each_with_index.map do |code, index|
  Catalog::Set.create!(collectible_type: "mtg", code:, name: "Upgrade Set #{code.upcase}", released_on: Date.new(2020 + index, 1, 1),
    content_digest: "upgrade-seed")
end

names = Array.new(50) { |index| format("Upgrade Dragon %02d", index + 1) }
entries = names.each_with_index.map do |name, index|
  set = sets[index % 2]
  identity = Catalog::Identity.create!(collectible_type: "mtg", external_key: "upgrade-identity-#{index}", name:, content_digest: "upgrade-seed")
  entry = Catalog::Entry.create!(collectible_type: "mtg", external_key: "upgrade-entry-#{index}", set:, identity:, number: (index + 1).to_s,
    language: "en", name:, kind: "card", released_on: set.released_on, content_digest: "upgrade-seed")
  MTG::Card.create!(identity:, mana_cost: "{R}", type_line: "Creature", oracle_text: "Seed text.")
  MTG::Printing.create!(entry:, rarity: "common", finishes: %w[nonfoil foil], layout: "normal", illustration_id: "upgrade-illustration-#{index}",
    scryfall_uri: "https://scryfall.com/card/#{set.code}/#{index + 1}",
    faces: [ { "name" => name, "mana_cost" => "{R}", "type_line" => "Creature", "oracle_text" => "Seed text.", "artist" => "Nobody", "image_uris" => {} } ])
  entry
end
Catalog::NameIndex.new("mtg").rebuild

ada, = User::Command.call(email: "ada@upgrade.example", password:)
grace = User.create!(name: "Grace", email_address: "grace@upgrade.example", password:)
grace.account.update!(currency: "EUR") # a non-default currency, so the next release's proof shows the column survives (spec 038 AC-4.7)
InstanceSetting.current.update!(sign_up_open: true)
[ ada, grace ].each { |user| user.sessions.create! }
# A live invitation code on Grace's household, so the next release's upgrade proof carries `household_invitations` across (spec 120 AC-4.5).
Household::Invitation.create_or_keep!(grace.membership.household)
# Grace's household on a plan other than the default, so the next release's upgrade proof carries `households.plan_key`
# across (spec 162). A stored count beside it carries `households.entry_count` across (spec 174); Grace owns nothing, so 0.
grace.membership.household.update!(plan_key: "family", entry_count: 0)
# A third user joins Ada's household by a code, as a person would, so that proof also carries a household of two (spec 120 AC-4.5).
mary = User.create!(name: "Mary", email_address: "mary@upgrade.example", password:)
Household::Joining.new(user: mary, code: Household::Invitation.create_or_keep!(ada.membership.household).invitation_code).join!
# Ada's and Mary's working state in their household collection, so the next release's proof carries two members' rows of
# one account across (spec 123 decision 9).
shared = mary.household_collection
[ ada, mary ].each do |member|
  NumberEntry.add!(account: shared, user: member, entry: entries.first, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16))
end
Scanner::Sitting.add!(account: shared, user: mary, printing: entries.first, finish: "nonfoil", reading_key: SecureRandom.hex(16))
# Mary borrows one of the household collection's copies into a deck of hers, so the next release's proof carries `loans`, a
# loan location and its borrowed lot across (spec 142, spec 031's coverage rule).
shelf = Location.create!(account: shared, name: "House Shelf")
lent = Lot.add!(account: shared, entry: entries.first, quantity: 2, finish: "nonfoil", location: shelf)
borrowing_deck = Deck::Creation.new(account: mary.account, name: "Borrowing Deck", format: "mtg/modern").tap(&:save!).deck
Loan::Borrowing.new(household: shared, borrower: mary, zone: borrowing_deck.zone("main"), picks: [ [ lent, 1 ] ]).call!
# A fourth joins the same way and Ada removes them, so the next release's proof carries an owed notice in
# `users.removed_from_household` across, beside that household of two (spec 122 AC-4.4).
joan = User.create!(name: "Joan", email_address: "joan@upgrade.example", password:)
Household::Joining.new(user: joan, code: Household::Invitation.create_or_keep!(ada.membership.household).invitation_code).join!
Household::Leaving.new(user: ada).remove!(joan.id)

# 50 printings x 2 finishes x 5 conditions x 4 prices = 2,000 lots for Ada; Grace's collection stays empty.
variants = %w[nonfoil foil].product(%w[near_mint lightly_played moderately_played heavily_played damaged], [ nil, 100, 250, 1999 ])
Lot.insert_all(entries.each_with_index.flat_map do |entry, index|
  variants.each_with_index.map do |(finish, condition, price), position|
    { account_id: ada.account_id, catalog_entry_id: entry.id, quantity: 1 + (index + position) % 7, finish:, condition:, price_paid_cents: price,
      lot_key: Lot.key_for(finish, condition, price), created_at: now, updated_at: now }
  end
end)
Scanner::Sitting.add!(account: ada.account, printing: entries.first, finish: "nonfoil", reading_key: SecureRandom.hex(16))

session = ada.sessions.first
selection = BulkSelection.for(session)
ada.account.lots.limit(3).pluck(:id).each { |lot_id| selection.marks.create!(lot_id:, account: ada.account) }
# `entries_before` is filled so the next release's proof carries the column across (spec 174).
BulkRemoval.create!(session:, account: ada.account, copies: 2, entries_before: 1,
  lots_data: [ { "catalog_entry_id" => entries.first.id, "finish" => "foil", "condition" => "damaged", "price_paid_cents" => nil, "quantity" => 2 } ])

Catalog::RefreshRun.create!(collectible_type: "mtg", trigger: "manual", status: "applied", source_version: "upgrade-seed", languages: "en",
  started_at: now - 60, finished_at: now, seen_count: 50, inserted_count: 50)
MTG::ArtBuild.create!(status: "finished", job_id: "upgrade-seed", catalog_version: "upgrade-seed", settings_digest: "upgrade-seed",
  index_file: "art-index-upgrade.bin.gz", started_at: now - 60, heartbeat_at: now, finished_at: now, total_count: 50, indexed_count: 50)
MTG::Artwork.create!(entry: entries.first, illustration_id: "upgrade-illustration-0", fingerprint: "\x00".b * 128, settings_digest: "upgrade-seed")
locations = [ "Binder A", "Shelf B" ].map { |location| Location.create!(account: ada.account, name: location) }
# A deck with a lot in a zone, so the upgrade proof carries decks, their zones and a placed lot across (spec 062 AC-9.2).
deck = Deck::Creation.new(account: ada.account, name: "Upgrade Deck", format: "mtg/modern").tap(&:save!).deck
Lot.add!(account: ada.account, entry: entries.first, quantity: 3, finish: "nonfoil", location: deck.zone("main"))
# A proxy beside the deck's lot, so the next release's upgrade proof carries `deck_proxies` across (spec 068 AC-8.6, spec 031's coverage rule).
Deck::Proxy.add!(account: ada.account, zone: deck.zone("sideboard"), entry: entries.first, finish: "foil", quantity: 2)
NumberEntry.add!(account: ada.account, entry: entries.first, quantity: 2, finish: "foil", line_key: SecureRandom.hex(16))
# A wish line beside it, so the next release's upgrade proof carries its destination and wish across (spec 118 AC-3.9).
NumberEntry.add!(account: ada.account, entry: entries.first, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16), destination: "wishlist")
# A wish for a printing and one for any printing, so the next release's upgrade proof carries `wishes` across (spec 110 AC-6.5).
Wish.add!(account: ada.account, identity: entries.first.identity, entry: entries.first, finish: "foil", quantity: 2, max_price_cents: 400, note: "Upgrade seed")
Wish.add!(account: ada.account, identity: entries.second.identity, quantity: 1)
# A Got it record, so the next release's upgrade proof carries `wish_acquisitions` across (spec 117 AC-5.3).
got_wish = ada.account.wishes.first
Wish::Acquisition.create!(session:, account: ada.account, lot: ada.account.lots.first, wish: got_wish, quantity: 1, wish_data: Wish::Acquisition.snapshot(got_wish))
# A build sitting with a cuts place and an action, so the next release's upgrade proof carries `deck_build_sittings` across
# (spec 173, spec 031's coverage rule).
Deck::BuildSitting.choose!(account: ada.account, user: ada, deck:, location: locations.first).record!({ "kind" => "undone", "sentence" => "Upgrade seed" })
plan = Object.new
def plan.fingerprint(checksum) = "upgrade-seed-#{checksum}"
upload = ImportUpload.store!(account: grace.account, bytes: "{}", plan:)
ActiveStorage::VariantRecord.create!(blob: upload.file.blob, variation_digest: "upgrade-seed")
Catalog::RefreshJob.set(wait: 1.year).perform_later("mtg", marker)

# The prices database (spec 081 decision 10): a row in each of its five tables, through its connection, with SQL because no
# price model exists yet. Each printing is named by its catalog entry's id, with no foreign key across the two files.
prices = PricesRecord.lease_connection
prices.execute("INSERT INTO price_sources (key, name, attribution, hosted_paid_allowed, created_at, updated_at) VALUES ('upgrade-source', 'Upgrade Source', 'Prices from the upgrade seed', 0, #{prices.quote(now)}, #{prices.quote(now)})")
source_id = prices.select_value("SELECT id FROM price_sources WHERE key = 'upgrade-source'")
prices.execute("INSERT INTO price_series (finish, currency, kind, created_at, updated_at) VALUES ('plain', 'USD', 'market', #{prices.quote(now)}, #{prices.quote(now)})")
series_id = prices.select_value("SELECT id FROM price_series WHERE finish = 'plain' AND currency = 'USD'")
entries.first(3).each_with_index do |entry, index|
  prices.execute("INSERT INTO current_prices (catalog_entry_id, price_source_id, price_series_id, cents, reported_on, changed_on) VALUES (#{entry.id}, #{source_id}, #{series_id}, #{100 + index}, '2026-11-12', '2026-11-12')")
  prices.execute("INSERT INTO price_changes (catalog_entry_id, price_source_id, price_series_id, recorded_on, cents) VALUES (#{entry.id}, #{source_id}, #{series_id}, '2026-11-12', #{100 + index})")
end
prices.execute("INSERT INTO price_changes (catalog_entry_id, price_source_id, price_series_id, recorded_on, cents) VALUES (#{entries.last.id}, #{source_id}, #{series_id}, '2026-11-12', NULL)")
# Two of the run's measurements (spec 111) and its three history columns (spec 119) are filled, so the next release's
# upgrade proof carries the columns across.
prices.execute("INSERT INTO price_refresh_runs (price_source_id, run_on, source_version, status, started_at, finished_at, created_at, updated_at, lines_read, database_bytes, history_level, history_rows, tracked_printings) VALUES (#{source_id}, '2026-11-12', 'upgrade-seed', 'finished', #{prices.quote(now)}, #{prices.quote(now)}, #{prices.quote(now)}, #{prices.quote(now)}, 3, 4096, 'tracked', 4, 3)")

# A fifth whose address isn't confirmed, so the next release's proof carries `users.unconfirmed_since` across (spec 175).
# Not among the users the harness signs in.
User.create!(name: "Linus", email_address: "linus@upgrade.example", password:, unconfirmed_since: now)

facts = { release: "next", password:, marker:, locations: locations.map(&:name),
  users: [ { email: ada.email_address, lots: ada.account.lots.count, names: }, { email: grace.email_address, lots: 0, names: [] } ] }
puts "UPGRADE-SEED-COMPLETE #{facts.to_json}"

# Builders for export files in the specs of spec 025 and spec 028.
module ImportHelpers
  # A stand-in plan for specs that store an upload before CollectionImport#plan is under test.
  FakePlan = Data.define(:value) { def fingerprint(_checksum) = value }

  def import_printing(**entry) = create(:mtg_printing, finishes: %w[nonfoil foil], entry: create(:catalog_entry, **entry)).entry

  # +location+ adds the version 3 field (a name, or nil for none) only when given: a version 1 or 2 row has none.
  def import_row(entry, quantity: 1, finish: nil, condition: nil, price_paid: nil, added_at: "2026-10-01T10:00:00Z", changed_at: added_at, location: :none)
    row = { "entry" => import_entry(entry), "quantity" => quantity, "finish" => finish, "condition" => condition, "price_paid" => price_paid,
            "added_at" => added_at, "changed_at" => changed_at }
    location == :none ? row : row.merge("location" => location)
  end

  # The `entry` object a file writes for a printing, as a lot's and a wish's.
  def import_entry(entry)
    { "collectible_type" => entry.collectible_type, "source_id" => entry.external_key, "name" => entry.name,
      "set_code" => entry.set.code, "collector_number" => entry.number, "language" => entry.language }
  end

  # A wish of a version 5 file (spec 116): a catalog entry makes a printing wish, a catalog identity an any-printing one.
  def import_wish(target, finish: nil, quantity: 1, note: nil, max_price: nil, added_at: "2026-10-01T10:00:00Z", changed_at: added_at)
    entry = (target if target.is_a?(Catalog::Entry))
    card = entry ? entry.identity : target
    { "identity" => { "collectible_type" => card.collectible_type, "source_id" => card.external_key, "name" => card.name },
      "entry" => entry && import_entry(entry), "finish" => finish, "quantity" => quantity, "max_price" => max_price, "note" => note,
      "added_at" => added_at, "changed_at" => changed_at }
  end

  def import_file(user, lots, **fields)
    { "format" => "collector-export", "format_version" => 1, "exported_at" => "2026-10-15T09:00:00Z",
      "profile" => { "name" => user.name, "email_address" => user.email_address, "collection_view" => user.collection_view },
      "currency" => "USD", "lots" => lots }.merge(fields.stringify_keys)
  end

  # A version 2 file (spec 029): the same, with its locations by name.
  def import_file_v2(user, lots, locations: [], **fields)
    import_file(user, lots, format_version: 2, locations: locations.map { |name| { "name" => name } }, **fields)
  end

  # A version 3 file (spec 032): the same, whose lots say where they are (see import_row's location:).
  def import_file_v3(user, lots, locations: [], **fields)
    import_file(user, lots, format_version: 3, locations: locations.map { |name| { "name" => name } }, **fields)
  end

  # A version 4 file (spec 062): the same, with its decks beside its places. A deck is a name (a Modern deck of the default type)
  # or the file's own hash; a lot's place may be a deck's zone, `{ "deck" => name, "zone" => key }` (see import_row's location:).
  # +proxies+ (spec 068) are the file's own hashes, none by default: version 4 requires the list.
  def import_file_v4(user, lots, locations: [], decks: [], proxies: [], **fields)
    decks = decks.map { |deck| deck.is_a?(Hash) ? deck.stringify_keys : { "name" => deck, "collectible_type" => "mtg", "format" => "modern" } }
    import_file(user, lots, format_version: 4, locations: locations.map { |name| { "name" => name } }, decks:, proxies:, **fields)
  end

  # A version 5 file (spec 116): the same, with its wishes (see import_wish), none by default: version 5 requires the list.
  def import_file_v5(user, lots, wishes: [], locations: [], decks: [], proxies: [], **fields)
    import_file_v4(user, lots, locations:, decks:, proxies:).merge("format_version" => 5, "wishes" => wishes, **fields.stringify_keys)
  end

  def import_io(data) = StringIO.new(data.is_a?(String) ? data : JSON.generate(data))

  def import_upload_file(data, type: "application/json", name: "export.json")
    Rack::Test::UploadedFile.new(import_io(data), type, original_filename: name)
  end

  # A held lot with the file's times, as the model specs of spec 025 make them.
  def held_lot(account, entry, quantity:, added_at: "2026-10-01T10:00:00Z", changed_at: added_at, **attributes)
    create(:lot, account:, entry:, quantity:, created_at: Time.iso8601(added_at), updated_at: Time.iso8601(changed_at), **attributes)
  end

  # A held wish with the times `import_wish` writes by default, so that a file's equal wish of it counts as unchanged.
  def held_wish(account, added_at: "2026-10-01T10:00:00Z", changed_at: added_at, **attributes)
    create(:wish, account:, created_at: Time.iso8601(added_at), updated_at: Time.iso8601(changed_at), **attributes)
  end

  # Previews +data+ for +account+ and stores it, as the preview page does; returns the ImportUpload. A file the preview
  # would not store (refused, problem rows, nothing to change) raises, so a spec cannot pass on a state the page never
  # reaches; +forced+ stores it anyway, for a spec that needs a stale upload. +user+ is who previews it, needed for a
  # household collection, which has none of its own.
  def store_import!(account:, data:, forced: false, user: account.user)
    bytes = data.is_a?(String) ? data : JSON.generate(data)
    import = CollectionImport.new(account:, user:, file: StringIO.new(bytes))
    raise ArgumentError, "the preview would not store this file" unless forced || (import.applicable? && !import.plan.nothing_to_change?)

    ImportUpload.store!(account:, user:, bytes:, plan: import.plan)
  end
end

RSpec.configure do |config|
  %i[model request system].each { |type| config.include ImportHelpers, type: }
end

# Households with many printings, for the specs of a plan's printing limit (spec 174).
module EntryLimitHelpers
  # Gives +account+ +count+ printings that no one held, one nonfoil copy of each, unplaced. Everything is inserted in bulk,
  # so that a limit's worth costs a few statements; each entry has its identity and its printing row, so a page that shows
  # it draws.
  #
  # @param account [Account]
  # @param count [Integer]
  # @return [Array<Integer>] the catalog entry ids, in the order made
  def fill_printings(account, count)
    return [] unless count.positive?

    set = create(:catalog_set, code: "f#{SecureRandom.hex(4)}")
    keys = Array.new(count) { |index| "filled-#{set.code}-#{index}" }
    identities = Catalog::Identity.insert_all!(keys.map { { collectible_type: "mtg", external_key: it, name: it, content_digest: "filled" } },
      returning: %w[id]).rows.flatten
    ids = Catalog::Entry.insert_all!(keys.zip(identities).map.with_index(1) do |(key, identity), number|
      { collectible_type: "mtg", external_key: key, catalog_set_id: set.id, catalog_identity_id: identity, number: number.to_s,
        language: "en", name: key, kind: "card", released_on: set.released_on, content_digest: "filled" }
    end, returning: %w[id]).rows.flatten
    MTG::Printing.insert_all!(ids.map do
      { catalog_entry_id: it, rarity: "common", finishes: %w[nonfoil foil], layout: "normal", faces: [], scryfall_uri: "https://scryfall.com/" }
    end)
    Lot.insert_all!(ids.map { { account_id: account.id, catalog_entry_id: it, quantity: 1, finish: "nonfoil", lot_key: Lot.key_for("nonfoil", nil, nil) } })
    ids
  end
end

RSpec.configure { |config| config.include EntryLimitHelpers }

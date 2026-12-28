require "rails_helper"

# Spec 173 AC-3.8: a row's copy limit and the copies it counts, from the rules Check deck judges (spec 079 decision 3).
RSpec.describe "A deck's copy limits", type: :model do
  let(:account) { create(:user).account }

  def deck_of(format) = create(:deck, account:, format:, name: "Deck #{format}")

  def card(name, type_line: "Instant", legalities: {}, identity: create(:catalog_identity, name:))
    entry = create(:catalog_entry, identity:, name:)
    create(:mtg_printing, entry:, legalities:, faces: [ { "name" => name, "type_line" => type_line, "image_uris" => {} } ])
    entry
  end

  def own(deck, zone, entry, quantity) = create_lot_in_zone(deck, zone, entry:, quantity:)
  def proxy(deck, zone, entry, quantity) = create(:deck_proxy, zone: deck.zone(zone), account:, entry:, finish: "nonfoil", quantity:)

  # The deck's limits, and each row's entry as the page loaded it, by printing.
  def read(deck)
    page = Deck::Page.new(Deck.includes(:location).find_by!(location_id: deck.location_id))
    entries = page.zones.flat_map { |zone| zone.groups.flat_map(&:rows) }.to_h { [ it.entry.id, it.entry ] }
    [ Catalog::DeckChecks.copy_limits("mtg", deck.format, page.zones), entries ]
  end

  def answer(limits, entry) = limits.limit(entry)&.then { [ it.count, it.reason ] }

  describe ".copy_limits" do
    it "limits a card to four across main and sideboard, counting owned and proxies of any printing", :aggregate_failures do
      deck = deck_of("modern")
      bolt = card("Lightning Bolt")
      other = card("Lightning Bolt", identity: bolt.identity)
      own(deck, "main", bolt, 2)
      proxy(deck, "sideboard", other, 3)
      limits, entries = read(deck)

      expect([ answer(limits, entries[bolt.id]), limits.held(entries[bolt.id]), limits.held(entries[other.id]) ]).to eq([ [ 4, nil ], 5, 5 ])
      expect(%w[main sideboard considering].map { limits.counts?(it) }).to eq([ true, true, false ])
    end

    it "limits a card to one for commander" do
      deck = deck_of("commander")
      ring = card("Sol Ring", type_line: "Artifact")
      own(deck, "main", ring, 1)
      limits, entries = read(deck)

      expect([ answer(limits, entries[ring.id]), limits.held(entries[ring.id]) ]).to eq([ [ 1, nil ], 1 ])
    end

    it "never limits a basic land" do
      deck = deck_of("commander")
      island = card("Island", type_line: "Basic Land — Island")
      own(deck, "main", island, 30)
      limits, entries = read(deck)

      expect([ answer(limits, entries[island.id]), limits.held(entries[island.id]) ]).to eq([ nil, 30 ])
    end

    it "gives a restricted card 1 with its reason, whichever counted printing says so" do
      deck = deck_of("vintage")
      plain = card("Ancestral Recall")
      restricted = card("Ancestral Recall", identity: plain.identity, legalities: { "vintage" => "restricted" })
      own(deck, "main", plain, 1)
      own(deck, "sideboard", restricted, 1)
      limits, entries = read(deck)

      expect(answer(limits, entries[plain.id])).to eq([ 1, "restricted to 1" ])
    end

    it "gives no limit and no counted zone without rules", :aggregate_failures do
      deck = deck_of("casual")
      bolt = card("Lightning Bolt")
      own(deck, "main", bolt, 9)
      limits, entries = read(deck)

      expect([ answer(limits, entries[bolt.id]), limits.held(entries[bolt.id]) ]).to eq([ nil, 0 ])
      expect(%w[main sideboard considering].map { limits.counts?(it) }).to eq([ false, false, false ])
    end

    it "never counts considering, and judges a card held only there by its own printing", :aggregate_failures do
      deck = deck_of("modern")
      bolt = card("Lightning Bolt")
      shock = card("Shock")
      own(deck, "main", bolt, 1)
      own(deck, "considering", bolt, 4)
      own(deck, "considering", shock, 2)
      limits, entries = read(deck)

      expect([ limits.held(entries[bolt.id]), limits.held(entries[shock.id]) ]).to eq([ 1, 0 ])
      expect(answer(limits, entries[shock.id])).to eq([ 4, nil ])
    end

    it "gives no limit to a card of another collectible than the deck's" do
      deck = deck_of("modern")
      limits, _entries = read(deck)

      expect(limits.limit(build_stubbed(:catalog_entry, collectible_type: "stranger"))).to be_nil
    end
  end
end

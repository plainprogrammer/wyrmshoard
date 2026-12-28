require "rails_helper"

# Spec 173 FR-1, FR-2: what a deck's build page reads, the count against its target and each row's controls.
RSpec.describe Deck::Build, type: :model do
  let(:account) { create(:user).account }

  def deck_of(format, name: "Deck #{format}") = create(:deck, account:, format:, name:)

  def card(name, type_line: "Instant", legalities: {}, finishes: %w[nonfoil foil])
    entry = create(:catalog_entry, name:, identity: create(:catalog_identity, name:))
    create(:mtg_printing, entry:, legalities:, finishes:, faces: [ { "name" => name, "type_line" => type_line, "image_uris" => {} } ])
    entry
  end

  def own(deck, zone, entry, quantity, **) = create_lot_in_zone(deck, zone, entry:, quantity:, **)
  def proxy(deck, zone, entry, quantity) = create(:deck_proxy, zone: deck.zone(zone), account: deck.account, entry:, finish: "nonfoil", quantity:)
  def free(entry, quantity, **) = create(:lot, account:, entry:, quantity:, **)

  def build_of(deck) = described_class.new(Deck.includes(:location).find_by!(location_id: deck.location_id), account: deck.account)

  def zone_of(build, key) = build.zones.find { it.location.zone == key }
  def row_of(build, key, entry) = zone_of(build, key).groups.flat_map(&:rows).find { it.entry.id == entry.id }

  # The control of one printing's row in one zone, read afresh.
  def control(deck, key, entry)
    build = build_of(deck)
    build.control(zone_of(build, key), row_of(build, key, entry))
  end

  describe "#count" do
    it "counts the counted zone against its target with its split, and leaves another collectible's row out", :aggregate_failures, :other_collecting do
      _owner, member = household_of_two
      deck = create(:deck, account: member.account, format: "modern")
      create_lot_in_zone(deck, "main", entry: card("Lightning Bolt"), quantity: 3)
      create(:deck_proxy, zone: deck.zone("main"), account: member.account, entry: card("Shock"), finish: "nonfoil", quantity: 2)
      lend_to_zone(member, deck, "main", entry: card("Island"), quantity: 1)
      create_lot_in_zone(deck, "main", entry: create(:catalog_entry, collectible_type: "other", name: "Thing"), quantity: 7)
      create_lot_in_zone(deck, "sideboard", entry: card("Negate"), quantity: 5)
      build = build_of(deck)

      expect(build.count.to_h).to eq(name: "Main", total: 6, target: 60, bound: :min, owned: 3, borrowed: 1, proxy: 2)
      expect(build.others.map(&:to_h)).to eq([ { name: "Sideboard", total: 5, target: 15 } ])
    end

    it "says to go under an exact or minimum target and over above an exact or maximum one", :aggregate_failures do
      words = lambda do |total, bound|
        count = Deck::Build::Count.new(name: "Main", total:, target: 60, bound:, owned: total, borrowed: 0, proxy: 0)
        [ count.to_go, count.over ]
      end

      expect([ words.(40, :exact), words.(40, :min), words.(40, :max) ]).to eq([ [ 20, nil ], [ 20, nil ], [ nil, nil ] ])
      expect([ words.(61, :exact), words.(61, :min), words.(61, :max) ]).to eq([ [ nil, 1 ], [ nil, nil ], [ nil, 1 ] ])
      expect([ words.(60, :exact), words.(60, :min), words.(60, :max) ]).to all(eq([ nil, nil ]))
      expect(Deck::Build::Count.new(name: "Main", total: 3, target: nil, bound: nil, owned: 3, borrowed: 0, proxy: 0).to_go).to be_nil
    end

    it "takes the commander line from the commanders held" do
      deck = deck_of("commander")
      own(deck, "commander", card("Atraxa"), 2)
      build = build_of(deck)

      expect([ build.count.target, build.others.map { [ it.name, it.total, it.target ] } ]).to eq([ 98, [ [ "Commander", 2, nil ] ] ])
    end

    it "falls back to the first zone with no target without a build answer", :aggregate_failures do
      deck = deck_of("commander")
      own(deck, "commander", card("Atraxa"), 1)
      allow(Catalog::DeckBuild).to receive(:answer).and_return(nil)
      build = build_of(deck)

      expect([ build.counted_zone.name, build.count.total, build.count.target, build.others ]).to eq([ "Commander", 1, nil, [] ])
    end

    it "falls back to the first zone with no target when the counted zone is missing" do
      deck = deck_of("modern")
      missing = Catalog::DeckBuild::Answer.new(counted: "gone", targets: [ Catalog::DeckBuild::Target.new(zone_key: "main", count: 60, bound: :min) ])
      allow(Catalog::DeckBuild).to receive(:answer).and_return(missing)
      build = build_of(deck)

      expect([ build.counted_zone.name, build.count.target, build.others.map(&:name) ]).to eq([ "Main", nil, [] ])
    end

    it "counts Main with no target for a casual deck" do
      deck = deck_of("casual")
      own(deck, "main", card("Shock"), 2)

      expect([ build_of(deck).count.total, build_of(deck).count.target ]).to eq([ 2, nil ])
    end
  end

  describe "#zone_on_screen" do
    it "is the zone of the key, else the counted zone", :aggregate_failures do
      build = build_of(deck_of("commander"))

      expect(build.zone_on_screen("considering").name).to eq("Considering")
      expect([ nil, "nowhere" ].map { build.zone_on_screen(it).name }).to eq(%w[Main Main])
    end
  end

  describe "#control" do
    it "offers every other zone from considering and considering from elsewhere", :aggregate_failures do
      deck = deck_of("commander")
      ring = card("Sol Ring")
      %w[commander main considering].each { own(deck, it, ring, 1) }
      names = ->(key) { control(deck, key, ring).targets.map(&:name) }

      expect(names.("considering")).to eq(%w[Commander Main])
      expect([ names.("main"), names.("commander") ]).to eq([ [ "Considering" ], [ "Considering" ] ])
      expect(control(deck, "main", ring).movable?).to be(true)
    end

    it "offers nothing on a row of borrowed copies only" do
      _owner, member = household_of_two
      deck = create(:deck, account: member.account, format: "modern")
      bolt = card("Lightning Bolt")
      lend_to_zone(member, deck, "main", entry: bolt, quantity: 2)
      found = control(deck, "main", bolt)

      expect([ found.movable?, found.targets, found.steps, found.fewer, found.more ]).to eq([ false, [], false, false, false ])
    end

    it "steps a several-copies card, not a one-copy card of one, but one holding two", :aggregate_failures do
      deck = deck_of("commander")
      ring = card("Sol Ring", type_line: "Artifact")
      island = card("Island", type_line: "Basic Land — Island")
      signet = card("Arcane Signet", type_line: "Artifact")
      own(deck, "main", ring, 1)
      own(deck, "main", island, 1)
      own(deck, "main", signet, 1)
      proxy(deck, "main", signet, 1)

      expect([ ring, island, signet ].map { control(deck, "main", it).steps }).to eq([ false, true, true ])
      expect([ ring, island ].map { control(deck, "main", it).fewer }).to eq([ false, true ])
      expect(control(deck, "main", ring).reason).to be_nil
    end

    it "steps nothing without a build answer, nor a row of another collectible", :aggregate_failures, :other_collecting do
      deck = deck_of("casual")
      thing = create(:catalog_entry, collectible_type: "other", name: "Thing")
      shock = card("Shock")
      create_lot_in_zone(deck, "main", entry: thing, quantity: 2)
      own(deck, "main", shock, 2)

      expect([ control(deck, "main", thing).steps, control(deck, "main", thing).movable? ]).to eq([ false, true ])
      allow(Catalog::DeckBuild).to receive(:answer).and_return(nil)
      expect([ control(deck, "main", shock).steps, control(deck, "main", shock).movable? ]).to eq([ false, true ])
    end

    it "disables more at the limit, never in considering", :aggregate_failures do
      deck = deck_of("modern")
      bolt = card("Lightning Bolt")
      own(deck, "main", bolt, 3)
      proxy(deck, "sideboard", bolt, 1)
      own(deck, "considering", bolt, 2)
      free(bolt, 1)

      main = control(deck, "main", bolt)
      expect([ main.more, main.reason, main.limit.count ]).to eq([ false, :limit, 4 ])
      expect(control(deck, "sideboard", bolt).reason).to eq(:limit)
      expect([ control(deck, "considering", bolt).more, control(deck, "considering", bolt).reason ]).to eq([ true, nil ])
    end

    it "disables more with no free copy of the printing" do
      deck = deck_of("casual")
      bolt = card("Lightning Bolt")
      other = create(:catalog_entry, identity: bolt.identity, name: bolt.name)
      own(deck, "main", bolt, 1)
      free(other, 3)
      found = control(deck, "main", bolt)

      expect([ found.more, found.reason, found.free_place, found.free_count ]).to eq([ false, :no_copy, nil, 0 ])
    end

    it "disables more when the next copy can't be moved", :aggregate_failures do
      deck = deck_of("casual")
      bolt = card("Lightning Bolt")
      shock = card("Shock")
      own(deck, "main", bolt, 1)
      own(deck, "main", shock, 1)
      free(bolt, 1, finish: "foil")
      free(shock, 1, condition: "near_mint")
      MTG::Printing.where(catalog_entry_id: bolt.id).update_all(finishes: [ "nonfoil" ])
      Lot.where(account:, catalog_entry_id: shock.id, location_id: nil).update_all(condition: "mangled")

      expect([ bolt, shock ].map { control(deck, "main", it).reason }).to eq(%i[not_saveable not_saveable])
    end

    it "names the next copy's place and its count", :aggregate_failures do
      deck = deck_of("casual")
      bolt = card("Lightning Bolt")
      shock = card("Shock")
      own(deck, "main", bolt, 1)
      own(deck, "main", shock, 1)
      binder = create(:location, account:, name: "Binder 2")
      free(bolt, 1, location: binder, finish: "foil")
      free(bolt, 1, location: binder, finish: "nonfoil")
      free(bolt, 9, location: create(:location, account:, name: "Shoebox"), finish: "nonfoil", condition: "damaged")
      free(shock, 1)

      found = control(deck, "main", bolt)
      expect([ found.more, found.free_place, found.free_count ]).to eq([ true, "Binder 2", 2 ])
      expect([ control(deck, "main", shock).free_place, control(deck, "main", shock).free_count ]).to eq([ nil, 1 ])
    end

    # A deck of +size+ rows, each with a free copy in a place, the first printing with no extension record.
    def deck_of_rows(size, place)
      deck = deck_of("modern", name: "Deck of #{size}")
      entries = [ create(:catalog_entry, name: "Bare #{size}") ] + Array.new(size - 1) { |n| card("Card #{size} #{n}") }
      entries.each do |entry|
        own(deck, "main", entry, 2)
        free(entry, 1, location: place)
      end
      Deck.includes(:location).find_by!(location_id: deck.location_id)
    end

    # The statements the page's whole read takes: the count, the other targets and every row's controls.
    def statements_to_read(deck)
      count_queries do
        build = described_class.new(deck, account:)
        build.count
        build.others
        build.zones.each { |zone| zone.groups.flat_map(&:rows).each { build.control(zone, it) } }
      end
    end

    it "runs the same number of statements for 2 rows and 20" do
      place = create(:location, account:, name: "Binder")
      statements = [ 2, 20 ].map { statements_to_read(deck_of_rows(it, place)) }

      expect(statements.uniq.size).to eq(1), "statements: #{statements.inspect}"
    end
  end
end

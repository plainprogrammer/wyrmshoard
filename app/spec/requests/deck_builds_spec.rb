require "rails_helper"

# Spec 173 Story 1, FR-1: the build page of one deck, its cuts place and "Done".
RSpec.describe "Deck build page", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:, name: "Izzet Tempo") }

  def html = Nokogiri::HTML5(response.body)
  def zone_section(name) = html.css("section.c-buildzone").find { it.at_css("h2").text == name }
  def rows(name) = zone_section(name).css("li.c-buildrow")
  def current_zone = html.css("section.c-buildzone.is-current").map { it.at_css("h2").text }
  def tabs = html.css("nav.c-zonetabs a").map { [ it.text.squish, it["aria-current"] ] }
  def count_line = html.at_css(".c-buildsum__count").text.squish
  def summary_line(part) = html.at_css(".c-buildsum__#{part}")&.text&.squish
  def cuts_line = html.at_css(".c-buildbar__cuts .c-cuts").text.squish

  def printing(name = "Lightning Bolt", type_line: "Instant", cost: "{R}", legalities: {}, mana_value: nil)
    entry = create(:catalog_entry, name:, identity: create(:catalog_identity, name:))
    create(:mtg_printing, entry:, legalities:, faces: [ { "name" => name, "type_line" => type_line, "mana_cost" => cost, "image_uris" => {} } ])
    create(:mtg_card, identity: entry.identity, mana_value:) if mana_value
    entry
  end

  def own(zone, entry = printing, quantity: 1, of: deck, **) = create_lot_in_zone(of, zone, entry:, quantity:, **)

  def proxy_in(zone, entry = printing, quantity: 1, of: deck)
    create(:deck_proxy, zone: of.zone(zone), account: of.account, entry:, finish: "nonfoil", quantity:)
  end

  context "when signed in" do
    before { sign_in_as(user) }

    describe "the page" do
      it "shows every zone with its rows and the empty sentence (AC-1.2)", :aggregate_failures do
        own("main", quantity: 2)

        get deck_build_path(deck)

        expect(response).to have_http_status(:ok)
        expect(html.css("section.c-buildzone h2").map(&:text)).to eq(%w[Main Sideboard Considering])
        expect(zone_section("Sideboard").at_css(".c-zone__empty").text).to eq("No cards in Sideboard yet.")
        expect(zone_section("Sideboard").css("ul")).to be_empty
      end

      it "draws a row's link, set, cost, tags and marker under its group (AC-1.2)", :aggregate_failures do
        bolt = printing(legalities: { "modern" => "banned" })
        own("main", bolt, quantity: 2)
        proxy_in("main", bolt)

        get deck_build_path(deck)

        row = rows("Main").sole
        expect(row["id"]).to eq("build-row-#{deck.zone('main').id}-#{bolt.id}")
        expect(row.at_css("a.c-buildrow__name")["href"]).to eq(catalog_entry_path(bolt, from: "collection", anchor: "copies"))
        expect(row.css(".c-buildrow__set, .c-proxy, .c-legal").map { it.text.squish }).to eq([ "#{bolt.set.code.upcase} · #{bolt.number}", "Proxy 1", "Banned" ])
        expect(row.at_css(".c-cost")).to be_present
        expect(zone_section("Main").at_css("h3.c-buildgroup").text.squish).to eq("Instants 3")
      end

      it "tags the borrowed copies of a row and names them in the split (AC-1.11)", :aggregate_failures do
        join_household(user, of: create(:user))
        own("main", printing, quantity: 3)
        lend_to_zone(user, deck, "main", entry: printing("Island", type_line: "Basic Land — Island", cost: ""), quantity: 2)

        get deck_build_path(deck)

        expect(rows("Main").filter_map { it.at_css(".c-borrowed")&.text }).to eq([ "Borrowed 2" ])
        expect(summary_line("split")).to eq("3 owned · 2 borrowed")
      end

      it "is named for the deck, with Check deck and Done, and no tools of later features (FR-1)", :aggregate_failures do
        get deck_build_path(deck)

        expect(html.at_css("title").text).to eq("Build Izzet Tempo · Wyrm's Hoard")
        expect(html.at_css("body")["class"]).to include("c-shell--build")
        expect(html.at_css("header.c-appbar--build .c-appbar__heading").text).to eq("Izzet Tempo")
        expect(html.at_css("header.c-appbar--build .c-appbar__sub").text).to eq("Building · Modern")
        expect(html.at_css("h1.c-build__title").text).to eq("Izzet Tempo")
        expect(html.at_css(".c-build__actions a[href='#{deck_check_path(deck)}']")["data-turbo-prefetch"]).to eq("false")
        expect(html.css("form[action='#{deck_build_path(deck)}'] input[name=_method][value=delete]").size).to eq(2)
        expect(html.at_css("meta[name='turbo-cache-control']")["content"]).to eq("no-cache")
        expect(html.css("main input[type=search], main .c-seg, .c-build__pull")).to be_empty
        expect(html.at_css("body > main + .c-buildbar + footer")).to be_present
      end

      it "shows the counted zone by default and the zone the address names (AC-1.3)", :aggregate_failures do
        own("main", quantity: 4)
        own("considering", printing("Shock"), quantity: 2)

        get deck_build_path(deck)
        expect(current_zone).to eq([ "Main" ])
        expect(tabs).to eq([ [ "Main 4", "true" ], [ "Sideboard 0", nil ], [ "Considering 2", nil ] ])
        expect(html.css("nav.c-zonetabs a").map { it["data-turbo-action"] }).to all(eq("replace"))
        expect(html.at_css("nav.c-zonetabs")["aria-label"]).to eq("Zones")

        get deck_build_path(deck, zone: "considering")
        expect(current_zone).to eq([ "Considering" ])
        expect(html.at_css("nav.c-zonetabs a[aria-current=true]")["href"]).to eq(deck_build_path(deck, zone: "considering"))

        get deck_build_path(deck, zone: "nowhere")
        expect(current_zone).to eq([ "Main" ])
      end

      it "counts another collectible's row in its zone's tab only (AC-1.15)", :aggregate_failures, :other_collecting do
        own("main", quantity: 4)
        create_lot_in_zone(deck, "main", entry: create(:catalog_entry, collectible_type: "other", name: "Thing"), quantity: 3)

        get deck_build_path(deck)

        expect(count_line).to eq("Main 4 of 60")
        expect(tabs.first).to eq([ "Main 7", "true" ])
        expect(rows("Main").size).to eq(2)
      end
    end

    describe "the count" do
      it "shows the count, split, facts and the other target of a Commander deck (AC-1.6)", :aggregate_failures do
        commander = create(:deck, account:, name: "Krenko", format: "commander")
        own("commander", printing("Krenko", mana_value: 4), of: commander)
        own("main", printing("Shock", mana_value: 1), of: commander, quantity: 51)
        proxy_in("main", printing("Opt", mana_value: 1), of: commander, quantity: 11)

        get deck_build_path(commander)

        expect(count_line).to eq("Main 62 of 99")
        expect(summary_line("split")).to eq("51 owned · 11 proxy")
        expect(summary_line("facts")).to eq("avg 1.0 · 37 to go")
        expect(summary_line("other")).to eq("Commander 1 of 1")
        expect(zone_section("Main").at_css(".c-buildzone__count").text).to eq("62 of 99")
        expect(zone_section("Considering").at_css(".c-buildzone__count").text).to eq("0 cards")
        expect(html.at_css(".c-buildsum .c-curve--mini")).to be_present
        expect(html.at_css(".c-build__shape .c-shape--bare .c-types")).to be_present
        expect(html.at_css(".c-build")["class"]).not_to include("c-build--bare")
      end

      it "says how far over a Commander deck is (AC-1.13)" do
        commander = create(:deck, account:, name: "Krenko", format: "commander")
        own("commander", printing("Krenko"), of: commander)
        own("main", printing("Mountain", type_line: "Basic Land — Mountain", cost: ""), of: commander, quantity: 101)

        get deck_build_path(commander)

        expect(summary_line("facts")).to eq("2 over")
      end

      it "shows a constructed deck against 60 and its sideboard against 15 (AC-1.8)", :aggregate_failures do
        own("main", quantity: 64)
        own("sideboard", printing("Negate"), quantity: 11)

        get deck_build_path(deck)

        expect(count_line).to eq("Main 64 of 60")
        expect(summary_line("facts").to_s).not_to match(/to go|over/)
        expect(summary_line("other")).to eq("Sideboard 11 of 15")
      end

      it "says what is left to go under 60 (AC-1.9, AC-1.14)", :aggregate_failures do
        own("main", quantity: 40)

        get deck_build_path(deck)

        expect(count_line).to eq("Main 40 of 60")
        expect(summary_line("facts")).to eq("20 to go")
        expect(summary_line("split")).to eq("40 owned")
      end

      it "has no target for a deck with no size, and no split with no cards (AC-1.10, AC-1.14)", :aggregate_failures do
        casual = create(:deck, account:, name: "Kitchen", format: "casual")

        get deck_build_path(casual)

        expect(count_line).to eq("Main 0")
        expect(summary_line("split")).to be_nil
        expect(summary_line("other")).to be_nil
      end

      it "is bare, with no target and no other line, for a format no longer registered (AC-1.10)", :aggregate_failures do
        deck.update!(format: "retired")
        allow(Catalog::DeckShape).to receive(:answer).and_return(nil)

        get deck_build_path(deck)

        expect(count_line).to eq("Main 0")
        expect(html.at_css(".c-build")["class"]).to include("c-build--bare")
        expect(html.css(".c-build__shape, .c-curve")).to be_empty
      end
    end

    describe "the bar and the links in" do
      it "links Build from the deck page and the check page (AC-1.1)", :aggregate_failures do
        [ deck_path(deck), deck_check_path(deck) ].each do |path|
          get path

          expect(html.at_css(".c-item__actions a[href='#{deck_build_path(deck)}']").text).to eq("Build")
        end
      end

      it "stores nothing on a read" do
        own("main")

        statements = write_statements_to("deck_build_sittings") do
          get deck_build_path(deck)
          get deck_build_cuts_place_path(deck)
        end

        expect(statements).to be_empty
      end

      it "has an empty last action until there is one, then says it (AC-1.12)", :aggregate_failures do
        get deck_build_path(deck)
        expect(html.at_css(".c-lastaction[role=status]").element_children).to be_empty
        expect(cuts_line).to eq("Cuts go to no location")

        Deck::BuildSitting.start!(account:, user:, deck:).record!({ "sentence" => "Cut Shock to no location." })
        get deck_build_path(deck)

        expect(html.at_css(".c-lastaction__text").text).to eq("Cut Shock to no location.")
      end
    end

    describe "the cuts place" do
      let(:place) { create(:location, account:, name: "Bulk box 2") }

      def options = html.css("select[name=location_id] option").map { [ it.text, it["value"] ] }

      def save(location_id, **params) = patch(deck_build_cuts_place_path(deck), params: { location_id:, kind: "personal", **params })

      it "offers places and none only (AC-2.11)", :aggregate_failures do
        place
        create(:location, account: create(:user).account, name: "Not mine")

        get deck_build_cuts_place_path(deck, view: "considering")

        expect(options).to eq([ [ "No location", "" ], [ "Bulk box 2", place.id.to_s ] ])
        expect(html.at_css("main form a.c-btn")["href"]).to eq(deck_build_path(deck, zone: "considering"))
        expect(html.at_css("main form input[name=view]")["value"]).to eq("considering")
      end

      it "saves a place and names it, for this deck only (AC-2.11, AC-2.13)", :aggregate_failures do
        other = create(:deck, account:, name: "Other")

        save(place.id, view: "considering")

        expect(response).to redirect_to(deck_build_path(deck, zone: "considering"))
        expect(response).to have_http_status(:see_other)
        follow_redirect!
        expect(cuts_line).to eq("Cuts go to Bulk box 2")
        expect(html.at_css(".c-build__headcuts b").text).to eq("Bulk box 2")
        get deck_build_cuts_place_path(deck)
        expect(html.at_css("select[name=location_id] option[selected]").text).to eq("Bulk box 2")
        get deck_build_path(other)
        expect(cuts_line).to eq("Cuts go to no location")
      end

      it "saves no location", :aggregate_failures do
        save(place.id)

        save("")

        expect(Deck::BuildSitting.sole.cuts_location).to be_nil
      end

      it "takes no zone's, another account's or an unknown id (AC-5.3)", :aggregate_failures do
        theirs = create(:location, account: create(:user).account, name: "Theirs")

        [ deck.zone("main").id, theirs.id, "#{place.id}abc", deck.location_id ].each do |id|
          save(id)
          expect(response).to have_http_status(:not_found), "#{id} was taken"
        end
        expect(Deck::BuildSitting.count).to eq(0)
      end

      it "reads no location once the place is removed (AC-2.12)" do
        save(place.id)
        place.destroy!

        get deck_build_path(deck)

        expect(cuts_line).to eq("Cuts go to no location")
      end

      it "is over after Done, which opens the deck page (AC-1.12)", :aggregate_failures do
        save(place.id)

        delete deck_build_path(deck), params: { kind: "personal" }

        expect(response).to redirect_to(deck_path(deck))
        expect(response).to have_http_status(:see_other)
        expect(Deck::BuildSitting.count).to eq(0)
        get deck_build_path(deck)
        expect(cuts_line).to eq("Cuts go to no location")
      end
    end

    describe "other accounts and collections" do
      it "is a 404 for another account's deck (AC-5.3)", :aggregate_failures do
        theirs = create(:deck, account: create(:user).account, name: "Theirs")

        [ -> { get deck_build_path(theirs) }, -> { get deck_build_cuts_place_path(theirs) },
          -> { patch deck_build_cuts_place_path(theirs), params: { location_id: "", kind: "personal" } },
          -> { delete deck_build_path(theirs), params: { kind: "personal" } } ].each do |request|
          instance_exec(&request)
          expect(response).to have_http_status(:not_found)
        end
        expect(Deck::BuildSitting.count).to eq(0)
      end
    end

    describe "its statements (AC-6.4)" do
      let(:place) { create(:location, account:, name: "Binder") }

      # A deck of +size+ rows in Main, each with owned and free copies and, but for the first printing, which has no extension
      # record, a proxy.
      def deck_of_rows(size)
        create(:deck, account:, name: "Deck of #{size}").tap do |made|
          entries = [ create(:catalog_entry, name: "Bare #{size}") ] + Array.new(size - 1) { printing("Card #{size} #{it}", mana_value: 2) }
          entries.each do |entry|
            own("main", entry, quantity: 2, of: made)
            proxy_in("main", entry, of: made) if entry.name.start_with?("Card")
            create(:lot, account:, entry:, location: place)
          end
        end
      end

      it "runs the same number of statements for 2 rows and 20" do
        decks = [ 2, 20 ].map { deck_of_rows(it) }
        get deck_build_path(decks.first)

        statements = decks.map { |made| count_queries { get deck_build_path(made) } }

        expect(statements.uniq.size).to eq(1), "statements: #{statements.inspect}"
      end
    end
  end

  describe "a household's deck" do
    let(:member) { household_of_two.last }
    let(:shared) { household_collection_of(member) }

    def house = @house ||= create(:deck, account: shared, name: "House")

    before do
      sign_in_as(member)
      use_household_collection(member)
    end

    it "refuses a cuts place or Done drawn for the other collection (AC-5.4)", :aggregate_failures do
      Deck::BuildSitting.start!(account: shared, user: member, deck: house)

      [ -> { patch deck_build_cuts_place_path(house), params: { location_id: "", **drawn_for_own } },
        -> { delete deck_build_path(house), params: drawn_for_own } ].each do |write|
        instance_exec(&write)
        expect(flash[:alert]).to eq(DrawnForCollection.message(shared))
      end
      expect(Deck::BuildSitting.sole.account).to eq(shared)
    end

    it "offers the household's places and words its lines for it (AC-5.5)", :aggregate_failures do
      create(:location, account: member.account, name: "My shelf")
      create(:location, account: shared, name: "House shelf")
      Deck::BuildSitting.start!(account: shared, user: member, deck: house).record!({ "sentence" => "Cut Shock to no location." })

      get deck_build_cuts_place_path(house)
      expect(html.css("select[name=location_id] option").map(&:text)).to eq([ "No location", "House shelf" ])
      get deck_build_path(house)
      expect(html.at_css(".c-lastaction__text").text).to eq("Cut Shock to no location in the household collection.")
    end
  end

  it "sends a visitor to sign in (AC-5.6)", :aggregate_failures do
    create(:user)
    path = deck_build_path(deck)

    [ -> { get path }, -> { delete path }, -> { get deck_build_cuts_place_path(deck) }, -> { patch deck_build_cuts_place_path(deck) } ].each do |request|
      instance_exec(&request)
      expect(response).to redirect_to(new_session_path)
    end
  end
end

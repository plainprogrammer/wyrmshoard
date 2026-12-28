require "rails_helper"

# Spec 173 Stories 2, 3 and 5, FR-3: what a row's buttons on a deck's build page write. A button is pressed as a browser
# presses it: the form the page drew is sent with its own fields.
RSpec.describe "Deck build actions", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:, name: "Izzet Tempo") }
  let(:box) { create(:location, account:, name: "Bulk box 2") }
  let(:sage) { printing("Evolution Sage") }

  def html = Nokogiri::HTML5(response.body)
  def alert = html.at_css(".c-status__message--alert")&.text&.squish
  def last_action = html.at_css(".c-lastaction__text")&.text
  def changed = Deck::Build::Action::CHANGED

  def printing(name, type_line: "Creature — Elf", finishes: %w[foil nonfoil])
    entry = create(:catalog_entry, name:, identity: create(:catalog_identity, name:))
    create(:mtg_printing, entry:, finishes:, faces: [ { "name" => name, "type_line" => type_line, "mana_cost" => "{G}", "image_uris" => {} } ])
    entry
  end

  def own(zone, entry = sage, quantity: 1, of: deck, **) = create_lot_in_zone(of, zone, entry:, quantity:, **)

  def proxy_in(zone, entry = sage, quantity: 1, finish: "nonfoil", of: deck)
    create(:deck_proxy, zone: of.zone(zone), account: of.account, entry:, finish:, quantity:)
  end

  def choose(place, of: deck, by: user) = Deck::BuildSitting.choose!(account: of.account, user: by, deck: of, location: place)

  def row_id(zone, entry = sage, of: deck) = "build-row-#{of.zone(zone).id}-#{entry.id}"
  def zone_anchor(zone, of: deck) = "build-zone-#{of.zone(zone).id}"

  # The form of one button of the build page as it stands: its verb, address and fields.
  def drawn(button_id, of: deck)
    get deck_build_path(of)
    button = html.at_css("button##{button_id}")
    raise "the page draws no button #{button_id}" unless button

    form = button.ancestors("form").first
    fields = form.css("input[type=hidden]").to_h { [ it["name"], it["value"] ] }.except("_method", "authenticity_token")
    [ (form.at_css("input[name=_method]")&.[]("value") || form["method"]).to_sym, form["action"], fields ]
  end

  def send_form((verb, action, params)) = public_send(verb, action, params:)

  def press(zone, button, entry = sage, of: deck) = send_form(drawn("#{row_id(zone, entry, of:)}-#{button}", of:))

  # What is in a zone or a place: [ finish, condition, price paid, quantity ] by lot, in no particular order.
  def lots_in(location, holder = account)
    holder.lots.where(location_id: location&.id).map { [ it.finish, it.condition, it.price_paid_cents, it.quantity ] }
  end

  def proxies_in(zone, of: deck) = Deck::Proxy.where(location_id: of.zone(zone).id).pluck(:finish, :quantity)

  def holdings = [ Lot.order(:id).pluck(:id, :location_id, :quantity), Deck::Proxy.order(:id).pluck(:id, :location_id, :quantity) ]

  def expect_refused(sentence)
    expect(response).to have_http_status(:unprocessable_content)
    expect(alert).to eq(sentence)
  end

  context "when signed in" do
    before { sign_in_as(user) }

    # The row's buttons act on at most 300 of its lots.
    describe "a row of many lots (AC-2.18)" do
      # Price paid is part of a lot's identity, so each of these is a lot of its own in the row.
      def many(zone, count, from: 0)
        location = deck.zone(zone)
        now = Time.current
        Lot.insert_all!(Array.new(count) do |index|
          price = from + index
          { account_id: account.id, catalog_entry_id: sage.id, location_id: location.id, quantity: 1, finish: "nonfoil",
            price_paid_cents: price, lot_key: Lot.key_for("nonfoil", nil, price, location.id), created_at: now, updated_at: now }
        end)
      end

      def card_args = [ deck, "main", sage.id ]
      def as_drawn(owned:, proxy: 0, **more) = { shown: { owned: owned.to_s, borrowed: "0", proxy: proxy.to_s, **more }, view: "main", kind: "personal" }

      def buttons_of_the_row(owned:, proxy: 0)
        {
          "Cut" => -> { post deck_build_card_cut_path(*card_args), params: as_drawn(owned:, proxy:, cuts: "") },
          "a move" => -> { post deck_build_card_move_path(*card_args), params: { to: "considering", **as_drawn(owned:, proxy:) } },
          "One more" => -> { post deck_build_card_copy_path(*card_args), params: as_drawn(owned:, proxy:) },
          "One fewer" => -> { delete deck_build_card_copy_path(*card_args), params: as_drawn(owned:, proxy:, cuts: "") }
        }
      end

      it "cuts a row of exactly 300 lots, and puts them all back", :aggregate_failures do
        many("main", 300)

        press("main", "cut")

        expect(account.lots.where(location_id: nil).count).to eq(300)
        expect(account.lots.where(location_id: deck.zone("main").id)).to be_empty

        send_form(drawn("build-undo"))

        expect(account.lots.where(location_id: deck.zone("main").id).count).to eq(300)
        expect(account.lots.where(location_id: nil)).to be_empty
      end

      it "changes nothing for any button of a row of 301 lots, and starts no sitting", :aggregate_failures do
        many("main", 301)

        buttons_of_the_row(owned: 301).each do |name, send_button|
          expect { send_button.call }.not_to change { holdings }, name
          expect_refused("This row holds too many separate lots to change at once. Move them in bulk mode from your collection.")
          expect(Deck::BuildSitting.count).to eq(0), name
        end
      end

      it "keeps the proxies and the last action of a refused row", :aggregate_failures do
        other = printing("Llanowar Elves")
        own("main", other)
        press("main", "cut", other)
        many("main", 301)
        proxy_in("main")

        expect { buttons_of_the_row(owned: 301, proxy: 1).fetch("Cut").call }.not_to change { holdings }

        expect(Deck::BuildSitting.sole.action_number).to eq(1)
        expect(last_action).to eq("Cut Llanowar Elves to no location.")
      end

      it "undoes only what the action recorded, however many lots the row holds by then", :aggregate_failures do
        own("main", quantity: 2, price_paid_cents: 9_999)
        press("main", "cut")
        undo = drawn("build-undo")
        many("main", 301)

        send_form(undo)

        expect(response).to have_http_status(:see_other)
        expect(account.lots.where(location_id: deck.zone("main").id).count).to eq(302)
        expect(account.lots.where(location_id: nil)).to be_empty
      end

      it "leaves bulk mode able to move the row's lots out of the zone", :aggregate_failures do
        many("main", 301)
        zone = deck.zone("main").id.to_s

        post collection_selection_path, params: { q: "Evolution Sage", location: zone, kind: "personal" }
        patch collection_selection_path, params: { rendered_q: "Evolution Sage", rendered_location: zone, all: "1", all_rendered: "1", header_toggled: "1", go: "move", kind: "personal" }
        expect(response).to redirect_to(new_collection_move_path)
        post collection_move_path, params: { to: box.id.to_s, kind: "personal" }

        expect(response).to have_http_status(:see_other)
        expect(account.lots.where(location_id: box.id).count).to eq(301)
        expect(account.lots.where(location_id: zone)).to be_empty
      end
    end

    describe "a row's buttons" do
      def buttons(zone) = html.css("##{row_id(zone)} .c-buildrow__actions > form > button, ##{row_id(zone)} .c-buildrow__moves > form > button")

      # A button's words in columns: without the narrow page's "Move to" and the card's name.
      def labels(zone)
        buttons(zone).map do |button|
          button.css(".c-buildrow__long, .c-sr").each(&:remove)
          button.text.squish
        end
      end

      it "has Cut and one move button to Considering outside it (AC-2.8)", :aggregate_failures do
        own("main")

        get deck_build_path(deck)

        expect(labels("main")).to eq([ "Cut", "To Considering" ])
        expect(buttons("main").map { it["id"] }).to eq([ "#{row_id('main')}-cut", "#{row_id('main')}-move-considering" ])
        expect(buttons("main").map { it["data-build-button"] }).to eq(%w[cut move-considering])
        move = buttons("main").last
        expect(move["class"].split).to include("c-btn", "c-buildrow__move")
        expect(move.at_css(".c-buildrow__long").text).to eq("Move to")
        expect(move.at_css(".c-sr").text).to eq(": Evolution Sage, #{sage.set.code.upcase} · #{sage.number}")
        expect(move.ancestors("form").first["data-turbo-action"]).to eq("replace")
      end

      it "has one button for each other zone in Considering (AC-2.7)", :aggregate_failures do
        commander = create(:deck, account:, name: "Krenko", format: "commander")
        own("considering")
        own("considering", of: commander)

        get deck_build_path(deck)
        expect(labels("considering")).to eq([ "Cut", "To Main", "To Sideboard" ])

        get deck_build_path(commander)
        ids = html.css("##{row_id('considering', of: commander)} button").map { it["data-build-button"] }
        expect(ids).to include("move-commander", "move-main")
      end

      it "has none on a row of borrowed copies only, which says why (AC-2.6)", :aggregate_failures do
        join_household(user, of: create(:user))
        lend_to_zone(user, deck, "main", entry: sage, quantity: 2)

        get deck_build_path(deck)

        row = html.at_css("##{row_id('main')}")
        expect(row.css("button, form")).to be_empty
        expect(row.css(".c-buildrow__free").map(&:text)).to eq([ "Borrowed copies leave by a return." ])
      end
    end

    describe "Cut" do
      it "moves owned copies to the cuts place, merged, with finish, condition and price (AC-2.1)", :aggregate_failures do
        choose(box)
        own("main", quantity: 2, finish: "nonfoil", condition: "near_mint", price_paid_cents: 150)
        create(:lot, account:, entry: sage, location: box, finish: "nonfoil", condition: "near_mint", price_paid_cents: 150)

        press("main", "cut")

        expect(response).to redirect_to(deck_build_path(deck, zone: "main", anchor: zone_anchor("main")))
        expect(response).to have_http_status(:see_other)
        expect(lots_in(box)).to eq([ [ "nonfoil", "near_mint", 150, 3 ] ])
        expect(account.lots.count).to eq(1)
        follow_redirect!
        expect(html.css("li.c-buildrow")).to be_empty
        expect(html.at_css(".c-buildsum__count").text.squish).to eq("Main 0 of 60")
        expect(last_action).to eq("Cut 2 Evolution Sage to Bulk box 2.")
      end

      it "takes copies to no location with no cuts place, and leaves a count of 1 out (AC-2.2)", :aggregate_failures do
        own("main")

        press("main", "cut")

        expect(account.lots.sole).to have_attributes(location_id: nil, quantity: 1)
        follow_redirect!
        expect(last_action).to eq("Cut Evolution Sage to no location.")
      end

      it "removes a proxy row and writes no lot (AC-2.3)", :aggregate_failures do
        proxy_in("main")
        proxy_in("main", finish: "foil")

        statements = write_statements_to("lots") { press("main", "cut") }

        expect(statements).to be_empty
        expect(Deck::Proxy.count).to eq(0)
        follow_redirect!
        expect(last_action).to eq("Cut Evolution Sage: removed 2 proxies.")
      end

      it "moves the owned copies and removes the proxies of one row (AC-2.4)", :aggregate_failures do
        choose(box)
        own("main", quantity: 2)
        proxy_in("main")

        press("main", "cut")

        expect(lots_in(box)).to eq([ [ nil, nil, nil, 2 ] ])
        expect(Deck::Proxy.count).to eq(0)
        follow_redirect!
        expect(last_action).to eq("Cut 2 Evolution Sage to Bulk box 2 and removed 1 proxy.")
      end

      it "leaves the borrowed lot and its loan as they were, and says they stay (AC-2.5, AC-5.7)", :aggregate_failures do
        join_household(user, of: create(:user))
        own("main")
        lend_to_zone(user, deck, "main", entry: sage, quantity: 2)
        lent = Lot.borrowed.sole
        loan = Loan.sole

        expect { press("main", "cut") }.not_to change { [ lent.reload.attributes, loan.reload.attributes ] }

        expect(response).to redirect_to(deck_build_path(deck, zone: "main", anchor: row_id("main")))
        expect(account.lots.sole.location_id).to be_nil
        follow_redirect!
        expect(last_action).to eq("Cut Evolution Sage to no location. 2 borrowed copies stay until returned.")
        expect(html.at_css("##{row_id('main')} .c-borrowed").text).to eq("Borrowed 2")
      end

      it "says one borrowed copy stays in the singular (AC-2.5)" do
        join_household(user, of: create(:user))
        proxy_in("main")
        lend_to_zone(user, deck, "main", entry: sage)

        press("main", "cut")
        follow_redirect!

        expect(last_action).to eq("Cut Evolution Sage: removed 1 proxy. 1 borrowed copy stays until returned.")
      end

      it "cuts a copy whose finish or condition is no longer offered, as it is (AC-2.14)" do
        lot = own("main")
        lot.update_columns(finish: "glossy", condition: "chewed", lot_key: Lot.key_for("glossy", "chewed", nil, lot.location_id))

        press("main", "cut")

        expect(account.lots.sole).to have_attributes(location_id: nil, finish: "glossy", condition: "chewed", quantity: 1)
      end

      it "changes nothing past 9,999 in a lot (AC-2.10)", :aggregate_failures do
        choose(box)
        own("main", finish: "foil")
        own("main", finish: "nonfoil")
        create(:lot, account:, entry: sage, location: box, finish: "nonfoil", quantity: 9_999)

        expect { press("main", "cut") }.not_to change { holdings }

        expect_refused("One lot can hold at most 9,999 copies.")
        expect(Deck::BuildSitting.sole.action).to be_nil
      end
    end

    describe "a move" do
      it "moves a whole row, merging lots and proxy lines (AC-2.9)", :aggregate_failures do
        own("main", quantity: 2, finish: "nonfoil")
        own("main", finish: "foil")
        proxy_in("main")
        proxy_in("main", finish: "foil")
        own("considering", finish: "nonfoil")
        proxy_in("considering")

        press("main", "move-considering")

        expect(response).to redirect_to(deck_build_path(deck, zone: "main", anchor: zone_anchor("main")))
        expect(lots_in(deck.zone("considering"))).to contain_exactly([ "nonfoil", nil, nil, 3 ], [ "foil", nil, nil, 1 ])
        expect(proxies_in("considering")).to contain_exactly([ "nonfoil", 2 ], [ "foil", 1 ])
        expect(lots_in(deck.zone("main"))).to be_empty
        expect(proxies_in("main")).to be_empty
        follow_redirect!
        expect(last_action).to eq("Moved 5 Evolution Sage to Considering.")
      end

      it "goes from Considering to each other zone (AC-2.7)", :aggregate_failures do
        own("considering")

        press("considering", "move-sideboard")

        expect(lots_in(deck.zone("sideboard"))).to eq([ [ nil, nil, nil, 1 ] ])
        follow_redirect!
        expect(last_action).to eq("Moved Evolution Sage to Sideboard.")

        press("sideboard", "move-considering")
        press("considering", "move-main")

        expect(lots_in(deck.zone("main"))).to eq([ [ nil, nil, nil, 1 ] ])
      end

      it "leaves the borrowed copies and says they stay (AC-2.9)", :aggregate_failures do
        join_household(user, of: create(:user))
        own("main")
        lend_to_zone(user, deck, "main", entry: sage)

        expect { press("main", "move-considering") }.not_to change { [ Lot.borrowed.sole.attributes, Loan.sole.attributes ] }

        expect(response).to redirect_to(deck_build_path(deck, zone: "main", anchor: row_id("main")))
        follow_redirect!
        expect(last_action).to eq("Moved Evolution Sage to Considering. 1 borrowed copy stays until returned.")
      end

      it "is a 404 for a move the page doesn't offer", :aggregate_failures do
        own("main")

        %w[sideboard main nowhere].each do |to|
          expect do
            post deck_build_card_move_path(deck, "main", sage.id), params: { to:, shown: { owned: "1", borrowed: "0", proxy: "0" }, kind: "personal" }
          end.not_to change { holdings }
          expect(response).to have_http_status(:not_found), "a move to #{to} was taken"
        end
        expect(Deck::BuildSitting.count).to eq(0)
      end

      it "moves a copy whose finish is no longer offered (AC-2.14)" do
        lot = own("main")
        lot.update_columns(finish: "glossy", lot_key: Lot.key_for("glossy", nil, nil, lot.location_id))

        press("main", "move-considering")

        expect(account.lots.sole).to have_attributes(location_id: deck.zone("considering").id, finish: "glossy")
      end

      it "changes nothing past 9,999 in a lot (AC-2.10)", :aggregate_failures do
        own("main", finish: "nonfoil")
        own("considering", finish: "nonfoil", quantity: 9_999)

        expect { press("main", "move-considering") }.not_to change { holdings }

        expect_refused("One lot can hold at most 9,999 copies.")
      end

      it "changes nothing past 9,999 in a proxy line (AC-2.10)", :aggregate_failures do
        own("main")
        proxy_in("main")
        proxy_in("considering", quantity: 9_999)

        expect { press("main", "move-considering") }.not_to change { holdings }

        expect_refused("A zone can hold at most 9,999 proxies of one printing and finish.")
      end
    end

    describe "the stepper" do
      def stepper(zone = "main", of: deck) = html.at_css("##{row_id(zone, of:)} .c-stepper")
      def more_button(zone = "main") = html.at_css("##{row_id(zone)}-more")
      def reason(zone = "main") = html.at_css("##{row_id(zone)}-reason")&.text
      def free_line = html.css("##{row_id('main')} .c-buildrow__free").map(&:text)
      def post_more = post(deck_build_card_copy_path(deck, "main", sage.id), params: { shown: shown_of_main, kind: "personal" })

      def shown_of_main
        { owned: Lot.where(location_id: deck.zone("main").id).sum(:quantity).to_s, borrowed: "0",
          proxy: Deck::Proxy.where(location_id: deck.zone("main").id).sum(:quantity).to_s }
      end

      it "is drawn with the row's copies and both buttons, named for the card (AC-3.1)", :aggregate_failures do
        join_household(user, of: create(:user))
        own("main", quantity: 2)
        proxy_in("main")
        lend_to_zone(user, deck, "main", entry: sage)

        get deck_build_path(deck)

        name = "Evolution Sage, #{sage.set.code.upcase} · #{sage.number}"
        expect([ stepper["role"], stepper["aria-label"] ]).to eq([ "group", "Copies of #{name}" ])
        expect(stepper.at_css(".c-stepper__count").text).to eq("4")
        expect(stepper.css("button").map { it.at_css(".c-sr").text }).to eq([ "One fewer: #{name}", "One more: #{name}" ])
        expect(stepper.css("button span[aria-hidden=true]").map(&:text)).to eq([ "−", "+" ])
        expect(stepper.css("button").map { it["data-build-button"] }).to eq(%w[fewer more])
        expect(stepper.css("form").map { it["data-turbo-action"] }).to eq(%w[replace replace])
        expect(html.at_css("##{row_id('main')} .c-buildrow__actions").element_children.first["class"]).to eq("c-stepper")
      end

      it "is not drawn for a one-copy card holding one, and a press sent anyway is a 404 (AC-3.2)", :aggregate_failures do
        commander = create(:deck, account:, name: "Krenko", format: "commander")
        own("main", of: commander)
        sent = { shown: { owned: "1", borrowed: "0", proxy: "0", cuts: "" }, kind: "personal" }

        get deck_build_path(commander)
        expect(stepper("main", of: commander)).to be_nil

        expect { post deck_build_card_copy_path(commander, "main", sage.id), params: sent }.not_to change { holdings }
        expect(response).to have_http_status(:not_found)
        expect { delete deck_build_card_copy_path(commander, "main", sage.id), params: sent }.not_to change { holdings }
        expect(response).to have_http_status(:not_found)
      end

      it "adds one copy of the printing from the next free place and names it (AC-3.6, AC-3.9)", :aggregate_failures do
        own("main")
        create(:lot, account:, entry: sage, location: box, quantity: 2)

        get deck_build_path(deck)
        expect(free_line).to eq([ "2 free in Bulk box 2" ])
        expect(more_button["disabled"]).to be_nil
        expect(more_button["aria-describedby"]).to be_nil

        press("main", "more")

        expect(response).to redirect_to(deck_build_path(deck, zone: "main", anchor: row_id("main")))
        expect(lots_in(deck.zone("main"))).to eq([ [ nil, nil, nil, 2 ] ])
        expect(lots_in(box)).to eq([ [ nil, nil, nil, 1 ] ])
        follow_redirect!
        expect(last_action).to eq("Added 1 Evolution Sage from Bulk box 2.")
      end

      it "takes a copy with no location first, and says so (AC-3.6)", :aggregate_failures do
        own("main")
        create(:lot, account:, entry: sage, location: box)
        create(:lot, account:, entry: sage)

        get deck_build_path(deck)
        expect(free_line).to eq([ "1 free with no location" ])
        press("main", "more")

        expect(lots_in(nil)).to be_empty
        expect(lots_in(box)).to eq([ [ nil, nil, nil, 1 ] ])
        follow_redirect!
        expect(last_action).to eq("Added 1 Evolution Sage from no location.")
      end

      it "never takes another printing's copy, a copy in a deck or the household's (AC-3.7, FR-3)", :aggregate_failures do
        join_household(user, of: create(:user))
        own("main")
        create(:lot, account:, entry: create(:mtg_printing, entry: create(:catalog_entry, name: "Evolution Sage", identity: sage.identity)).entry)
        own("main", of: create(:deck, account:, name: "Other"))
        create(:lot, account: household_collection_of(user), entry: sage)

        get deck_build_path(deck)
        expect(more_button["disabled"]).to eq("disabled")
        expect(reason).to eq("No free copy of this printing to add.")

        expect { press("main", "more") }.not_to change { holdings }
        expect_refused("No free copy of this printing to add.")
      end

      it "is disabled at the limit, with the reason as its description (AC-3.8, AC-3.10)", :aggregate_failures do
        own("main", quantity: 3)
        own("sideboard")
        create(:lot, account:, entry: sage)

        get deck_build_path(deck)

        expect(more_button["disabled"]).to eq("disabled")
        expect(more_button["aria-describedby"]).to eq("#{row_id('main')}-reason")
        expect(reason).to eq("At the limit of 4 copies.")
        expect(free_line).to eq([ "At the limit of 4 copies." ])
        expect(more_button.ancestors("form").first["action"]).to eq(deck_build_card_copy_path(deck, "main", sage.id))

        expect { post_more }.not_to change { holdings }
        expect_refused("At the limit of 4 copies.")
      end

      it "is disabled for a next copy that can't be moved, as Add to deck says (AC-3.11, AC-3.12)", :aggregate_failures do
        own("main")
        create(:lot, account:, entry: sage).update_columns(finish: "glossy", lot_key: Lot.key_for("glossy", nil, nil))
        sentence = "Nothing changed. Evolution Sage (#{sage.set.code.upcase} · #{sage.number}) can't be moved until it is edited."

        get deck_build_path(deck)
        expect(more_button["disabled"]).to eq("disabled")
        expect(reason).to eq(sentence)

        expect { post_more }.not_to change { holdings }
        expect_refused(sentence)
      end

      it "adds nothing past 9,999 in the zone's lot", :aggregate_failures do
        deck.update!(format: "casual")
        own("main", quantity: 9_999)
        create(:lot, account:, entry: sage)

        expect { press("main", "more") }.not_to change { holdings }
        expect_refused("One lot can hold at most 9,999 copies.")
      end

      it "takes a proxy first, of two proxy lines the later (AC-3.3)", :aggregate_failures do
        own("main")
        older = proxy_in("main")
        proxy_in("main", finish: "foil")

        press("main", "fewer")

        expect(response).to redirect_to(deck_build_path(deck, zone: "main", anchor: row_id("main")))
        expect(Deck::Proxy.all).to eq([ older ])
        expect(lots_in(deck.zone("main"))).to eq([ [ nil, nil, nil, 1 ] ])
        follow_redirect!
        expect(last_action).to eq("Removed 1 proxy of Evolution Sage.")
      end

      it "then takes an owned copy of the later lot to the cuts place (AC-3.3)", :aggregate_failures do
        choose(box)
        first = own("main", quantity: 2, finish: "nonfoil")
        later = own("main", finish: "foil")

        press("main", "fewer")

        expect(later.reload.location_id).to eq(box.id)
        expect(first.reload.quantity).to eq(2)
        follow_redirect!
        expect(last_action).to eq("Took 1 Evolution Sage out to Bulk box 2.")
      end

      it "takes the row away with its last copy, owned or proxy (AC-3.4)", :aggregate_failures do
        deck.update!(format: "casual")
        own("main")

        press("main", "fewer")

        expect(response).to redirect_to(deck_build_path(deck, zone: "main", anchor: zone_anchor("main")))
        follow_redirect!
        expect(html.at_css("##{row_id('main')}")).to be_nil
        expect(last_action).to eq("Took 1 Evolution Sage out to no location.")

        proxy_in("main")
        press("main", "fewer")

        expect(Deck::Proxy.count).to eq(0)
      end

      it "takes out a copy whose finish is no longer offered, as it is (AC-2.14)" do
        lot = own("main")
        lot.update_columns(finish: "glossy", lot_key: Lot.key_for("glossy", nil, nil, lot.location_id))

        press("main", "fewer")

        expect(account.lots.sole).to have_attributes(location_id: nil, finish: "glossy")
      end

      it "adds once when a + is sent twice (AC-5.1)", :aggregate_failures do
        own("main")
        create(:lot, account:, entry: sage, quantity: 3)
        form = drawn("#{row_id('main')}-more")

        send_form(form)
        expect { send_form(form) }.not_to change { holdings }

        expect_refused(changed)
      end

      it "refuses a − after the cuts place changed, but still adds (AC-5.2)", :aggregate_failures do
        own("main")
        create(:lot, account:, entry: sage)
        fewer = drawn("#{row_id('main')}-fewer")
        more = drawn("#{row_id('main')}-more")
        choose(box)

        expect { send_form(fewer) }.not_to change { holdings }
        expect_refused(Deck::Build::Action::CUTS_CHANGED)

        send_form(more)
        expect(lots_in(deck.zone("main"))).to eq([ [ nil, nil, nil, 2 ] ])
      end
    end

    describe "a repeat or a stale page" do
      it "acts once when the same Cut is sent twice (AC-5.1)", :aggregate_failures do
        choose(box)
        own("main", quantity: 2)
        form = drawn("#{row_id('main')}-cut")

        send_form(form)
        expect { send_form(form) }.not_to change { holdings }

        expect_refused(changed)
        expect(changed).to eq("That card changed since this page was drawn. Nothing was changed.")
        expect(last_action).to eq("Cut 2 Evolution Sage to Bulk box 2.")
      end

      it "acts once when the same move is sent twice (AC-5.1)", :aggregate_failures do
        own("main")
        form = drawn("#{row_id('main')}-move-considering")

        send_form(form)
        expect { send_form(form) }.not_to change { holdings }

        expect_refused(changed)
      end

      it "refuses a row whose owned or proxy count is not the one shown (AC-5.1)", :aggregate_failures do
        own("main")
        cut = drawn("#{row_id('main')}-cut")
        proxy_in("main")

        expect { send_form(cut) }.not_to change { holdings }

        expect_refused(changed)
        expect(html.at_css("##{row_id('main')} .c-proxy").text).to eq("Proxy 1")
      end

      it "refuses a row whose borrowed count is not the one shown (AC-5.1)", :aggregate_failures do
        join_household(user, of: create(:user))
        own("main")
        lend_to_zone(user, deck, "main", entry: sage)
        cut = drawn("#{row_id('main')}-cut")
        lend_to_zone(user, deck, "main", entry: sage)

        expect { send_form(cut) }.not_to change { holdings }

        expect_refused(changed)
      end

      it "refuses a cut after the cuts place changed, but still moves (AC-5.2)", :aggregate_failures do
        choose(box)
        own("main")
        cut = drawn("#{row_id('main')}-cut")
        move = drawn("#{row_id('main')}-move-considering")
        choose(create(:location, account:, name: "Shelf"))

        expect { send_form(cut) }.not_to change { holdings }
        expect_refused("The cuts place changed since this page was drawn. Nothing was changed.")

        send_form(move)
        expect(response).to have_http_status(:see_other)
        expect(lots_in(deck.zone("considering"))).to eq([ [ nil, nil, nil, 1 ] ])
      end

      it "refuses a cut after the cuts place was removed (AC-5.2)" do
        choose(box)
        own("main")
        cut = drawn("#{row_id('main')}-cut")
        box.destroy!

        send_form(cut)

        expect_refused(Deck::Build::Action::CUTS_CHANGED)
      end
    end

    describe "what isn't there (AC-5.3)" do
      def shown = { shown: { owned: "1", borrowed: "0", proxy: "0", cuts: "" }, to: "considering", kind: "personal" }

      def expect_not_found(path)
        expect { post path, params: shown }.not_to change { holdings }
        expect(response).to have_http_status(:not_found), "#{path} answered #{response.status}"
      end

      it "is a 404 for another account's deck, an unknown zone key and an unknown printing id", :aggregate_failures do
        theirs = create(:deck, account: create(:user).account, name: "Theirs")
        own("main", of: theirs)
        own("main")

        [ deck_build_card_cut_path(theirs, "main", sage.id), deck_build_card_move_path(theirs, "main", sage.id),
          deck_build_card_cut_path(deck, "nowhere", sage.id), deck_build_card_cut_path(deck, "main", sage.id + 9_999),
          deck_build_card_cut_path(deck, "main", "#{sage.id}abc"), deck_build_card_move_path(deck, "main", sage.external_key) ].each do |path|
          expect_not_found(path)
        end
        expect(Deck::BuildSitting.count).to eq(0)
      end

      it "reads a known printing with no row in the zone as a changed row", :aggregate_failures do
        own("main")

        post deck_build_card_cut_path(deck, "sideboard", sage.id), params: shown

        expect_refused(changed)
        expect(Deck::BuildSitting.count).to eq(0)
      end
    end

    describe "its statements (AC-6.5)" do
      # A deck of +size+ rows in Main, each with owned copies and a proxy; the last one's button is pressed.
      def deck_of_rows(size)
        create(:deck, account:, name: "Deck of #{size}").tap do |made|
          size.times do |n|
            entry = printing("Card #{size} #{n}")
            own("main", entry, quantity: 2, of: made)
            proxy_in("main", entry, of: made)
            create(:lot, account:, entry:, quantity: 2)
          end
          choose(box, of: made)
        end
      end

      def last_entry(made) = Catalog::Entry.find(Deck::Proxy.where(location_id: made.zone("main").id).maximum(:catalog_entry_id))

      %w[cut move-considering more fewer].each do |button|
        it "runs the same number of statements on a small and a large deck, for #{button}", :aggregate_failures do
          decks = [ 2, 20 ].map { deck_of_rows(it) }

          statements = decks.map do |made|
            form = drawn("#{row_id('main', last_entry(made), of: made)}-#{button}", of: made)
            count_queries { send_form(form) }.tap { expect(response).to have_http_status(:see_other) }
          end

          expect(statements.uniq.size).to eq(1), "statements: #{statements.inspect}"
        end
      end
    end
  end

  describe "a household's deck" do
    def member = @member ||= household_of_two.last
    def shared = household_collection_of(member)
    def house = @house ||= create(:deck, account: shared, name: "House")

    before do
      sign_in_as(member)
      use_household_collection(member)
      own("main", of: house)
    end

    it "refuses a form drawn for the other collection (AC-5.4)", :aggregate_failures do
      verb, action, fields = drawn("#{row_id('main', of: house)}-cut", of: house)

      expect { send_form([ verb, action, fields.merge("kind" => "personal") ]) }.not_to change { holdings }

      expect(flash[:alert]).to eq(DrawnForCollection.message(shared))
    end

    it "says the household collection in its lines (AC-5.5)", :aggregate_failures do
      press("main", "cut", of: house)
      follow_redirect!

      expect(shared.lots.sole.location_id).to be_nil
      expect(last_action).to eq("Cut Evolution Sage to no location in the household collection.")
    end

    it "names the household collection when it refuses a row of too many lots (AC-2.18)", :aggregate_failures do
      stub_const("Deck::Build::Action::ROW_LIMIT", 0)

      expect { press("main", "cut", of: house) }.not_to change { holdings }

      expect_refused("This row holds too many separate lots to change at once. Move them in bulk mode from the household collection.")
    end
  end

  it "sends a visitor to sign in (AC-5.6)", :aggregate_failures do
    own("main")

    [ deck_build_card_cut_path(deck, "main", sage.id), deck_build_card_move_path(deck, "main", sage.id),
      deck_build_card_copy_path(deck, "main", sage.id) ].each do |path|
      expect { post path }.not_to change { holdings }
      expect(response).to redirect_to(new_session_path)
    end
    delete deck_build_card_copy_path(deck, "main", sage.id)
    expect(response).to redirect_to(new_session_path)
  end
end

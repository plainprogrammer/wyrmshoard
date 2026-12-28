require "rails_helper"

# Spec 173 Story 4: "Undo" of the last action of a deck's build page. Buttons are pressed as a browser presses them, with
# the form the page drew.
RSpec.describe "Deck build Undo", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:, name: "Izzet Tempo") }
  let(:box) { create(:location, account:, name: "Bulk box 2") }
  let(:sage) { printing("Evolution Sage") }

  def html = Nokogiri::HTML5(response.body)
  def alert = html.at_css(".c-status__message--alert")&.text&.squish
  def last_action = html.at_css(".c-lastaction__text")&.text
  def undo_button = html.at_css(".c-lastaction button#build-undo")
  def changed = Deck::Build::Undo::CHANGED
  def nothing = Deck::Build::Undo::NOTHING

  def printing(name)
    entry = create(:catalog_entry, name:, identity: create(:catalog_identity, name:))
    create(:mtg_printing, entry:, faces: [ { "name" => name, "type_line" => "Creature — Elf", "mana_cost" => "{G}", "image_uris" => {} } ])
    entry
  end

  def own(zone, entry = sage, quantity: 1, of: deck, **) = create_lot_in_zone(of, zone, entry:, quantity:, **)

  def proxy_in(zone, quantity: 1, finish: "nonfoil", entry: sage, of: deck)
    create(:deck_proxy, zone: of.zone(zone), account: of.account, entry:, finish:, quantity:)
  end

  def choose(place) = Deck::BuildSitting.choose!(account:, user:, deck:, location: place)

  def row_id(zone, entry = sage, of: deck) = "build-row-#{of.zone(zone).id}-#{entry.id}"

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
  def undo(of: deck) = send_form(drawn("build-undo", of:))

  # Everything the collection holds, by where it is and what it is; lot ids and added times are not restored (AC-4.2).
  def holdings(holder = account)
    [ holder.lots.pluck(:location_id, :catalog_entry_id, :finish, :condition, :price_paid_cents, :quantity).map(&:inspect).sort,
      Deck::Proxy.where(account_id: holder.id).pluck(:location_id, :catalog_entry_id, :finish, :quantity).map(&:inspect).sort ]
  end

  def expect_refused(sentence)
    expect(response).to have_http_status(:unprocessable_content)
    expect(alert).to eq(sentence)
  end

  context "when signed in" do
    before { sign_in_as(user) }

    describe "putting it back (AC-4.2)" do
      # A row of two lots and two proxy lines in Main, a matching lot in the cuts place and in Considering, and a free copy.
      def stock
        choose(box)
        own("main", quantity: 2, finish: "nonfoil", condition: "near_mint", price_paid_cents: 150)
        own("main", finish: "foil")
        proxy_in("main")
        proxy_in("main", finish: "foil", quantity: 2)
        create(:lot, account:, entry: sage, location: box, finish: "nonfoil", condition: "near_mint", price_paid_cents: 150)
        own("considering", finish: "foil")
        proxy_in("considering")
      end

      def expect_put_back
        before = holdings
        yield
        expect(holdings).not_to eq(before)

        undo

        expect(response).to redirect_to(deck_build_path(deck, zone: "main", anchor: row_id("main")))
        expect(response).to have_http_status(:see_other)
        expect(holdings).to eq(before)
        follow_redirect!
        expect(last_action).to eq("Undone: Evolution Sage is back as it was.")
        expect(undo_button).to be_nil
      end

      it "puts a cut row back: copies, proxies, finish, condition and price", :aggregate_failures do
        stock

        expect_put_back { press("main", "cut") }
      end

      it "puts a moved row back", :aggregate_failures do
        stock

        expect_put_back { press("main", "move-considering") }
      end

      it "takes a + back to the place it came from", :aggregate_failures do
        stock
        deck.update!(format: "casual")

        expect_put_back { press("main", "more") }
      end

      it "brings a − back into the zone, a proxy and then a copy", :aggregate_failures do
        stock
        deck.update!(format: "casual")

        expect_put_back { press("main", "fewer") }
        Deck::Proxy.where(location_id: deck.zone("main").id).delete_all
        expect_put_back { press("main", "fewer") }
      end

      it "makes a removed proxy line again, without judging its finish", :aggregate_failures do
        line = proxy_in("main")
        line.update_columns(finish: "glossy")

        expect_put_back { press("main", "cut") }
      end

      it "leaves the borrowed lot and its loan as they were (AC-5.7)", :aggregate_failures do
        join_household(user, of: create(:user))
        own("main")
        lend_to_zone(user, deck, "main", entry: sage, quantity: 2)

        expect { expect_put_back { press("main", "cut") } }.not_to change { [ Lot.borrowed.sole.attributes, Loan.sole.attributes ] }
      end
    end

    it "gives back only the action's number (AC-4.4)", :aggregate_failures do
      choose(box)
      own("main", quantity: 2)
      press("main", "cut")
      Lot.add!(account:, entry: sage, location: box)
      own("main")

      undo

      expect(account.lots.where(location_id: deck.zone("main").id).sum(:quantity)).to eq(3)
      expect(account.lots.where(location_id: box.id).sum(:quantity)).to eq(1)
    end

    it "gives back only the action's proxies, merged, and leaves the rest (AC-4.4)", :aggregate_failures do
      proxy_in("main", quantity: 2)
      press("main", "move-considering")
      Deck::Proxy.sole.change_quantity!(5)
      proxy_in("main", quantity: 4)

      undo

      expect(Deck::Proxy.where(location_id: deck.zone("main").id).sum(:quantity)).to eq(6)
      expect(Deck::Proxy.where(location_id: deck.zone("considering").id).sum(:quantity)).to eq(3)
    end

    describe "copies changed since (AC-4.3)" do
      def expect_cannot_undo
        form = drawn("build-undo")
        yield
        expect { send_form(form) }.not_to change { holdings }
        expect_refused(changed)
        expect(changed).to eq("That can't be undone: those copies have changed since. Nothing was changed.")
      end

      it "changes nothing when one of the moved identities is short", :aggregate_failures do
        choose(box)
        own("main", finish: "foil")
        own("main", quantity: 2, finish: "nonfoil")
        press("main", "cut")

        expect_cannot_undo { account.lots.find_by!(finish: "nonfoil").revise!(quantity: 1) }
      end

      it "changes nothing when the copies have left the place", :aggregate_failures do
        choose(box)
        own("main")
        press("main", "cut")

        expect_cannot_undo { account.lots.sole.revise!(location: create(:location, account:)) }
      end

      it "changes nothing when a proxy line holds fewer than it gained", :aggregate_failures do
        own("main")
        proxy_in("main", quantity: 2)
        press("main", "move-considering")

        expect_cannot_undo { Deck::Proxy.sole.change_quantity!(1) }
      end
    end

    describe "past 9,999 (AC-4.5)" do
      it "changes nothing when a lot would pass it", :aggregate_failures do
        own("main", finish: "foil")
        own("main", finish: "nonfoil")
        press("main", "cut")
        own("main", finish: "nonfoil", quantity: 9_999)

        expect { undo }.not_to change { holdings }

        expect_refused("One lot can hold at most 9,999 copies.")
        expect(undo_button).to be_present
      end

      it "changes nothing when a proxy line would pass it", :aggregate_failures do
        own("main")
        proxy_in("main")
        press("main", "cut")
        proxy_in("main", quantity: 9_999)

        expect { undo }.not_to change { holdings }

        expect_refused("A zone can hold at most 9,999 proxies of one printing and finish.")
      end
    end

    it "returns a copy that \"One more\" took from no location (AC-4.2)", :aggregate_failures do
      own("main")
      create(:lot, account:, entry: sage, quantity: 2)
      before = holdings
      press("main", "more")

      undo

      expect(response).to have_http_status(:see_other)
      expect(holdings).to eq(before)
    end

    it "sends a copy to no location when the place it came from is gone (AC-4.6)", :aggregate_failures do
      own("main")
      create(:lot, account:, entry: sage, location: box)
      press("main", "more")
      box.destroy!

      undo

      expect(response).to have_http_status(:see_other)
      expect(account.lots.where(location_id: nil).sum(:quantity)).to eq(1)
      expect(account.lots.where(location_id: deck.zone("main").id).sum(:quantity)).to eq(1)
    end

    describe "sent twice or late (AC-4.7)" do
      it "finds nothing to undo the second time", :aggregate_failures do
        own("main")
        press("main", "cut")
        form = drawn("build-undo")

        send_form(form)
        expect { send_form(form) }.not_to change { holdings }

        expect_refused(nothing)
        expect(nothing).to eq("There's nothing to undo.")
      end

      it "never undoes a later action from an older page", :aggregate_failures do
        other = printing("Llanowar Elves")
        own("main")
        own("main", other)
        press("main", "cut")
        older = drawn("build-undo")
        press("main", "cut", other)

        expect { send_form(older) }.not_to change { holdings }

        expect_refused(nothing)
        expect(last_action).to eq("Cut Llanowar Elves to no location.")
        expect(undo_button).to be_present
      end

      # "Done" ends the sitting, and the next one counts its actions from the start again.
      it "never undoes an action of a sitting begun after Done", :aggregate_failures do
        other = printing("Llanowar Elves")
        own("main")
        own("main", other)
        press("main", "cut")
        older = drawn("build-undo")
        delete deck_build_path(deck), params: { kind: "personal" }
        press("main", "cut", other)

        expect { send_form(older) }.not_to change { holdings }

        expect_refused(nothing)
        expect(last_action).to eq("Cut Llanowar Elves to no location.")
      end

      it "finds nothing to undo before any action", :aggregate_failures do
        post deck_build_undo_path(deck), params: { mark: "1-0", kind: "personal" }

        expect_refused(nothing)
        expect(Deck::BuildSitting.count).to eq(0)
      end
    end

    it "can't undo into a removed zone (AC-4.8)", :aggregate_failures do
      own("sideboard")
      press("sideboard", "cut")
      form = drawn("build-undo")
      deck.zone("sideboard").destroy!

      expect { send_form(form) }.not_to change { holdings }

      expect_refused(changed)
    end

    it "can't undo into a zone a change of format dropped (AC-4.8)", :aggregate_failures do
      own("sideboard")
      press("sideboard", "cut")
      form = drawn("build-undo")
      patch deck_format_path(deck), params: { deck: { format: "mtg/commander" }, kind: "personal" }
      expect(deck.reload.zones.map(&:zone)).not_to include("sideboard")

      expect { send_form(form) }.not_to change { holdings }

      expect_refused(changed)
    end

    it "is a 404 once the deck is removed (AC-4.8)", :aggregate_failures do
      own("main")
      press("main", "cut")
      form = drawn("build-undo")
      delete deck_path(deck), params: { kind: "personal" }

      expect { send_form(form) }.not_to change { holdings }

      expect(response).to have_http_status(:not_found)
    end

    it "offers only the latest action, and none after undoing (AC-4.1)", :aggregate_failures do
      own("main")
      own("considering", printing("Llanowar Elves"))
      get deck_build_path(deck)
      expect(undo_button).to be_nil

      press("main", "cut")
      follow_redirect!
      expect(html.css(".c-lastaction button").map(&:text)).to eq([ "Undo" ])
      expect(undo_button["data-build-button"]).to eq("undo")
      expect(undo_button["class"]).to eq("c-btn c-btn--ghost c-btn--sm")
      expect(undo_button.ancestors("form").first["data-turbo-action"]).to eq("replace")

      undo
      follow_redirect!
      expect(undo_button).to be_nil
    end

    it "is a 404 for another account's deck", :aggregate_failures do
      theirs = create(:deck, account: create(:user).account, name: "Theirs")

      post deck_build_undo_path(theirs), params: { mark: "1-1", kind: "personal" }

      expect(response).to have_http_status(:not_found)
    end

    describe "its statements (AC-6.5)" do
      def deck_of_rows(size)
        create(:deck, account:, name: "Deck of #{size}").tap do |made|
          size.times do |n|
            entry = printing("Card #{size} #{n}")
            own("main", entry, quantity: 2, of: made)
            proxy_in("main", entry:, of: made)
          end
        end
      end

      def last_entry(made) = Catalog::Entry.find(Deck::Proxy.where(location_id: made.zone("main").id).maximum(:catalog_entry_id))

      it "runs the same number of statements on a small and a large deck", :aggregate_failures do
        statements = [ 2, 20 ].map { deck_of_rows(it) }.map do |made|
          press("main", "cut", last_entry(made), of: made)
          form = drawn("build-undo", of: made)
          count_queries { send_form(form) }.tap { expect(response).to have_http_status(:see_other) }
        end

        expect(statements.uniq.size).to eq(1), "statements: #{statements.inspect}"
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
      press("main", "cut", of: house)
    end

    it "says the household collection in its line (AC-5.5)", :aggregate_failures do
      undo(of: house)
      follow_redirect!

      expect(shared.lots.sole.location_id).to eq(house.zone("main").id)
      expect(last_action).to eq("Undone: Evolution Sage is back as it was in the household collection.")
    end

    it "refuses a form drawn for the other collection (AC-5.4)", :aggregate_failures do
      verb, action, fields = drawn("build-undo", of: house)

      expect { send_form([ verb, action, fields.merge("kind" => "personal") ]) }.not_to change { holdings(shared) }

      expect(flash[:alert]).to eq(DrawnForCollection.message(shared))
    end
  end

  it "sends a visitor to sign in (AC-5.6)" do
    create(:user)

    post deck_build_undo_path(deck)

    expect(response).to redirect_to(new_session_path)
  end
end

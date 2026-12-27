require "rails_helper"

# Spec 159, issue #604: the Add to deck form sent twice acts once, whatever it uses. Spec 167, issue #619: the page that
# refuses the second send chooses nothing for the collector. Each example sends the form as its page drew it, so what a page
# shows is read from the page and never typed here.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the collections, the deck and the card each page's examples start from
RSpec.describe "Sending Add to deck twice", type: :request do
  let(:card) { create(:mtg_printing, entry: create(:catalog_entry, name: "Lightning Bolt"), finishes: %w[nonfoil foil]).entry }
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:, name: "Izzet Tempo") }
  let(:main) { deck.zone("main") }
  let(:copies_changed) { Deck::Proxy::UseCopies::CHANGED }

  def html = Nokogiri::HTML5(response.body)
  def errors = html.css(".c-field__error").map { it.text.squish }
  def under(field) = html.css("#deck_addition_#{field}-error").map { it.text.squish }
  def labels = html.css("fieldset.c-pick label.c-check").map { it.text.squish }
  def radios = html.css("fieldset.c-pick input[type=radio]").map { [ it["value"], it["checked"].present? ] }

  # What the page's form would post untouched: where to, and every named control with the value it was drawn with.
  def drawn_form
    form = html.at_css("main form.c-form")
    fields = form.css("input[name]:not([type=submit]):not([type=radio])").to_h { [ it["name"], it["value"].to_s ] }
    form.css("input[type=radio][checked]").each { fields[it["name"]] = it["value"] }
    form.css("select[name]").each { fields[it["name"]] = it.at_css("option[selected]")&.[]("value").to_s }
    [ form["action"], fields ]
  end

  # The form of the page as it opens, with a zone, a choice and a number filled in.
  def opened(use:, quantity: "2", zone: main)
    get new_catalog_entry_deck_addition_path(card)
    action, fields = drawn_form
    [ action, fields.merge("zone_id" => zone.id.to_s, "use" => use, "quantity" => quantity) ]
  end

  def send_form((action, fields)) = post(action, params: fields)

  # Runs the block once, after the request has looked up the zone and before its write begins: each write opens with this call.
  def before_the_write(receiver, opening)
    ran = false
    allow(receiver).to receive(opening).and_wrap_original do |original, *arguments, **options, &block|
      unless ran
        ran = true
        yield
      end
      original.call(*arguments, **options, &block)
    end
  end

  describe "My copies" do
    let(:lot) { create(:lot, account:, entry: card, finish: "nonfoil", quantity: 5) }

    before do
      sign_in_as(user)
      lot
    end

    def free = account.lots.free.sum(:quantity)
    def in_main = main.lots.sum(:quantity)

    it "moves once and refuses the second send (AC-1.1)", :aggregate_failures do
      form = opened(use: "copies")

      send_form(form)
      expect(response).to have_http_status(:see_other)
      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(under(:quantity)).to eq([ copies_changed ])
      expect(errors).to eq([ copies_changed ])
      expect([ free, in_main ]).to eq([ 3, 2 ])
    end

    it "draws the refused page from the collection now, and its form moves once more (AC-1.2)", :aggregate_failures do
      form = opened(use: "copies")
      2.times { send_form(form) }

      expect(labels.first).to eq("My copies (3 free: 3 with no location)")
      again = drawn_form
      expect(again.last.values_at("zone_id", "use", "quantity", "shown_copies")).to eq([ main.id.to_s, "copies", "2", "3" ])

      send_form(again)
      expect(response).to have_http_status(:see_other)
      send_form(again)
      expect(under(:quantity)).to eq([ copies_changed ])
      expect([ free, in_main ]).to eq([ 1, 4 ])
    end

    it "shows only the changed sentence for a number that no longer fits or is no number (AC-1.4)", :aggregate_failures do
      form = opened(use: "copies", quantity: "3")

      send_form(form)
      send_form(form)
      expect(errors).to eq([ copies_changed ])

      send_form([ form.first, form.last.merge("quantity" => "x") ])
      expect(errors).to eq([ copies_changed ])
      expect(in_main).to eq(3)
    end

    it "says there is no free copy, as before, when the first send took every one (AC-1.5)", :aggregate_failures do
      form = opened(use: "copies", quantity: "5")

      2.times { send_form(form) }

      expect(response).to have_http_status(:unprocessable_content)
      expect(under(:use)).to eq([ "You have no free copy of Lightning Bolt to use." ])
      expect(errors).to eq([ "You have no free copy of Lightning Bolt to use." ])
      expect(in_main).to eq(5)
    end

    it "does not check a send that shows nothing (AC-1.6)", :aggregate_failures do
      action, fields = opened(use: "copies")
      fields = fields.except("shown_copies")

      2.times { send_form([ action, fields ]) }
      expect(response).to have_http_status(:see_other)
      send_form([ action, fields.merge("shown_copies" => "") ])

      expect(response).to have_http_status(:unprocessable_content) # 2 asked of the 1 left
      expect(under(:quantity)).to eq([ "Enter a number from 1 to 1." ])
      expect(in_main).to eq(4)
    end

    it "refuses a shown count that is not the count, whatever it is" do
      action, fields = opened(use: "copies")

      send_form([ action, fields.merge("shown_copies" => "05") ])

      expect(under(:quantity)).to eq([ copies_changed ])
    end

    it "sends plain digits, so a count in the thousands still matches (decision 1)", :aggregate_failures do
      lot.update!(quantity: 1_000)
      action, fields = opened(use: "copies")

      expect(fields["shown_copies"]).to eq("1000")
      send_form([ action, fields ])
      expect(response).to have_http_status(:see_other)
    end

    it "answers 404 for a zone that is gone, and judges nothing before a zone and a choice are there (AC-1.7)", :aggregate_failures do
      action, fields = opened(use: "copies")
      stale = fields.merge("shown_copies" => "9")

      send_form([ action, stale.merge("zone_id" => "0") ])
      expect(response).to have_http_status(:not_found)

      send_form([ action, stale.merge("zone_id" => "", "use" => "") ])
      expect(response).to have_http_status(:unprocessable_content)
      expect(errors).to eq([ Deck::Addition::CHOOSE_ZONE, Deck::Addition::CHOOSE_USE ])
    end

    it "judges the count as the write reads it (AC-1.8)", :aggregate_failures do
      form = opened(use: "copies")
      before_the_write(Lot, :transaction) do
        Deck::Addition.new(account:, entry: card, zone_id: main.id.to_s, use: "copies", quantity: "2").save
      end

      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(under(:quantity)).to eq([ copies_changed ])
      expect([ free, in_main ]).to eq([ 3, 2 ])
    end

    it "acts when the free count is as shown though a copy has changed place (AC-1.9)", :aggregate_failures do
      lot.update!(location: create(:location, account:, name: "Blue binder"))
      form = opened(use: "copies")
      lot.update!(location: create(:location, account:, name: "Red box"))

      send_form(form)

      expect(response).to have_http_status(:see_other)
      expect(in_main).to eq(2)
    end
  end

  describe "A printing with one finish or none, every free copy taken by the first send" do
    before do
      sign_in_as(user)
      deck
    end

    { "one finish" => [ %w[nonfoil], "proxy:nonfoil" ], "no finish" => [ [], "proxy" ] }.each do |listed, (finishes, proxy)|
      context "with #{listed}" do
        let(:card) { create(:mtg_printing, entry: create(:catalog_entry, name: "Lightning Bolt"), finishes:).entry }

        it "leaves the proxy unchecked, so sending the page as drawn records nothing (spec 167 AC-1.1, AC-1.2)", :aggregate_failures do
          create(:lot, account:, entry: card, quantity: 2)
          form = opened(use: "copies")

          2.times { send_form(form) }

          expect(response).to have_http_status(:unprocessable_content)
          expect(under(:use)).to eq([ "You have no free copy of Lightning Bolt to use." ])
          expect(radios).to eq([ [ proxy, false ] ])
          again = drawn_form
          expect(again.last.values_at("zone_id", "quantity", "use")).to eq([ main.id.to_s, "2", nil ])

          send_form(again)

          expect(response).to have_http_status(:unprocessable_content)
          expect(under(:use)).to eq([ Deck::Addition::CHOOSE_USE ])
          expect([ account.deck_proxies.count, main.lots.sum(:quantity) ]).to eq([ 0, 2 ])
        end
      end
    end
  end

  describe "Household copies, in the household collection" do
    let(:members) { household_of_two }
    let(:user) { members.first }
    let(:account) { household_collection_of(user) }

    before do
      sign_in_as(user)
      use_household_collection(user)
      create(:lot, account:, entry: card, finish: "nonfoil", quantity: 5)
    end

    it "moves once and refuses the second send (AC-1.3)", :aggregate_failures do
      form = opened(use: "copies")

      2.times { send_form(form) }

      expect(response).to have_http_status(:unprocessable_content)
      expect(under(:quantity)).to eq([ copies_changed ])
      expect(labels.first).to eq("Household copies (3 free: 3 with no location)")
      expect([ account.lots.free.sum(:quantity), main.lots.sum(:quantity) ]).to eq([ 3, 2 ])
    end

    context "with a printing of one finish" do
      let(:card) { create(:mtg_printing, entry: create(:catalog_entry, name: "Lightning Bolt"), finishes: %w[nonfoil]).entry }

      it "leaves the proxy unchecked once the first send took every copy (spec 167 AC-1.4)", :aggregate_failures do
        form = opened(use: "copies", quantity: "5")

        2.times { send_form(form) }

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "The household collection has no free copy of Lightning Bolt to use." ])
        expect(radios).to eq([ [ "proxy:nonfoil", false ] ])
      end
    end
  end

  describe "Borrow from the household collection" do
    let(:members) { household_of_two }
    let(:user) { members.last }
    let(:shared) { household_collection_of(user) }
    let(:held_back) { create(:lot, account: shared, entry: card, finish: "nonfoil", quantity: 5) }

    before do
      sign_in_as(user)
      held_back
    end

    def free = shared.lots.free.sum(:quantity)
    def borrowed = shared.lots.borrowed.sum(:quantity)

    def borrow_behind_the_request
      Deck::Addition.new(account:, entry: card, user:, stamp: Household::Crossing.stamp(user.household_collection),
        zone_id: main.id.to_s, use: "household", quantity: "2").save
    end

    it "borrows once and refuses the second send (AC-2.1)", :aggregate_failures do
      form = opened(use: "household")

      send_form(form)
      expect(response).to have_http_status(:see_other)
      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(under(:quantity)).to eq([ copies_changed ])
      expect(errors).to eq([ copies_changed ])
      expect([ free, borrowed ]).to eq([ 3, 2 ])
    end

    it "draws the refused page with the household's count now, and its form borrows once more (AC-2.2)", :aggregate_failures do
      form = opened(use: "household")
      2.times { send_form(form) }

      expect(labels.first).to eq("Borrow from the household collection (3 free: 3 with no location)")
      again = drawn_form
      expect(again.last.values_at("use", "quantity", "shown_household")).to eq([ "household", "2", "3" ])

      send_form(again)
      expect(response).to have_http_status(:see_other)
      expect([ free, borrowed ]).to eq([ 1, 4 ])
    end

    it "says the household has no free copy, as before, when the first send borrowed every one (AC-2.3)", :aggregate_failures do
      form = opened(use: "household", quantity: "5")

      2.times { send_form(form) }

      expect(errors).to eq([ "The household collection has no free copy of Lightning Bolt to use." ])
      expect(borrowed).to eq(5)
    end

    context "with a printing of one finish" do
      let(:card) { create(:mtg_printing, entry: create(:catalog_entry, name: "Lightning Bolt"), finishes: %w[nonfoil]).entry }

      it "leaves the proxy unchecked once the first send borrowed every copy (spec 167 AC-1.3)", :aggregate_failures do
        form = opened(use: "household", quantity: "5")

        2.times { send_form(form) }

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "The household collection has no free copy of Lightning Bolt to use." ])
        expect(radios).to eq([ [ "proxy:nonfoil", false ] ])
      end
    end

    it "judges each choice against its own count (AC-2.4)", :aggregate_failures do
      create(:lot, account:, entry: card, finish: "nonfoil", quantity: 3)
      action, fields = opened(use: "household")

      send_form([ action, fields ])
      expect(response).to have_http_status(:see_other)
      send_form([ action, fields.merge("use" => "copies") ])

      expect(response).to have_http_status(:see_other)
      expect([ borrowed, account.lots.free.sum(:quantity) ]).to eq([ 2, 1 ])
    end

    it "shows only the changed sentence for a number that no longer fits (AC-2.5)", :aggregate_failures do
      form = opened(use: "household", quantity: "3")

      2.times { send_form(form) }

      expect(errors).to eq([ copies_changed ])
      expect(borrowed).to eq(3)
    end

    it "does not check a send that shows nothing (AC-2.5)", :aggregate_failures do
      action, fields = opened(use: "household")

      2.times { send_form([ action, fields.except("shown_household") ]) }

      expect(response).to have_http_status(:see_other)
      expect(borrowed).to eq(4)
    end

    it "refuses a page drawn for another household before judging what it showed (AC-2.5)", :aggregate_failures do
      action, fields = opened(use: "household")

      send_form([ action, fields.merge("shown_household" => "9", "household_stamp" => "0" * 64) ])

      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq(DrawnForCollection::RELOAD)
      expect(borrowed).to eq(0)
    end

    it "judges the count as the write reads it (AC-1.8)", :aggregate_failures do
      form = opened(use: "household")
      before_the_write(Household::Crossing, :write) { borrow_behind_the_request }

      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(under(:quantity)).to eq([ copies_changed ])
      expect([ free, borrowed ]).to eq([ 3, 2 ])
    end
  end

  describe "A proxy" do
    let(:proxy_changed) { Deck::Proxy::AddCopy::CHANGED }

    before do
      sign_in_as(user)
      deck
    end

    def proxies(zone = main) = account.deck_proxies.where(location_id: zone.id).sum(:quantity)
    def record(finish: "nonfoil", quantity: 1, zone: main, entry: card, to: account)
      Deck::Proxy.add!(account: to, zone:, entry:, finish:, quantity:)
    end

    it "sends a count of 0, and no count for a choice that is not offered (decision 1)" do
      _action, fields = opened(use: "proxy:nonfoil")

      expect(fields.slice("shown_copies", "shown_household", "shown_proxies")).to eq("shown_proxies" => "0")
    end

    it "keeps the cap's sentence for a count that still holds", :aggregate_failures do
      record(quantity: Deck::Proxy::MAX_QUANTITY)

      send_form(opened(use: "proxy:nonfoil", quantity: "1"))

      expect(under(:quantity)).to eq([ Deck::Proxy::FULL_MESSAGE ])
      expect(proxies).to eq(Deck::Proxy::MAX_QUANTITY)
    end

    it "records once and refuses the second send (AC-3.1)", :aggregate_failures do
      form = opened(use: "proxy:nonfoil")

      send_form(form)
      expect(response).to have_http_status(:see_other)
      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(under(:quantity)).to eq([ proxy_changed ])
      expect(errors).to eq([ proxy_changed ])
      expect(proxies).to eq(2)
    end

    it "keeps what was typed and chosen, and the refused page's form records once more (AC-3.2)", :aggregate_failures do
      form = opened(use: "proxy:nonfoil")
      2.times { send_form(form) }

      again = drawn_form
      expect(again.last.values_at("zone_id", "use", "quantity", "shown_proxies")).to eq([ main.id.to_s, "proxy:nonfoil", "2", "2" ])

      send_form(again)
      expect(response).to have_http_status(:see_other)
      send_form(again)
      expect(under(:quantity)).to eq([ proxy_changed ])
      expect(proxies).to eq(4)
    end

    it "judges the card's proxies over every zone, finish and printing (AC-3.3)", :aggregate_failures do
      other_printing = create(:mtg_printing, entry: create(:catalog_entry, name: "Lightning Bolt", identity: card.identity)).entry
      sideboard = deck.zone("sideboard")
      [ { zone: sideboard }, { finish: "foil" }, { entry: other_printing } ].each do |change|
        form = opened(use: "proxy:nonfoil")
        record(**change)

        send_form(form)
        expect(under(:quantity)).to eq([ proxy_changed ]), "after a proxy with #{change.keys.first} changed"
        send_form(drawn_form)
        expect(response).to have_http_status(:see_other)
      end
    end

    it "refuses a page drawn before a proxy of the card was removed (AC-3.3)", :aggregate_failures do
      held = record(zone: deck.zone("sideboard"))
      form = opened(use: "proxy:nonfoil")
      held.destroy!

      send_form(form)

      expect(under(:quantity)).to eq([ proxy_changed ])
      expect(proxies).to eq(0)
    end

    it "does not count free copies, another card's proxies or another account's (AC-3.4)", :aggregate_failures do
      form = opened(use: "proxy:nonfoil")
      create(:lot, account:, entry: card, finish: "nonfoil", quantity: 1)
      record(entry: create(:mtg_printing, finishes: %w[nonfoil]).entry)
      stranger = create(:user).account
      record(to: stranger, zone: create(:deck, account: stranger).zone("main"))

      send_form(form)

      expect(response).to have_http_status(:see_other)
    end

    it "does not check a send that shows nothing (AC-3.5)", :aggregate_failures do
      action, fields = opened(use: "proxy:nonfoil")

      2.times { send_form([ action, fields.except("shown_proxies") ]) }

      expect(response).to have_http_status(:see_other)
      expect(proxies).to eq(4)
    end

    it "shows only the proxy sentence for a number or a finish the write would refuse (AC-3.6)", :aggregate_failures do
      action, fields = opened(use: "proxy:nonfoil")
      stale = fields.merge("shown_proxies" => "9")

      send_form([ action, stale.merge("quantity" => "0") ])
      expect(errors).to eq([ proxy_changed ])
      send_form([ action, stale.merge("use" => "proxy:etched") ])
      expect(errors).to eq([ proxy_changed ])
      expect(proxies).to eq(0)
    end

    it "judges the count as the write reads it (AC-1.8)", :aggregate_failures do
      form = opened(use: "proxy:nonfoil")
      before_the_write(Deck::Proxy, :transaction) { record(quantity: 2) }

      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(under(:quantity)).to eq([ proxy_changed ])
      expect(proxies).to eq(2)
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers

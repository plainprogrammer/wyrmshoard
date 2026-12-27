require "rails_helper"

# Spec 165, issue #613: the deck page's Add proxy form sent twice records once. Each example sends the form as its page drew
# it, so what a page shows is read from the page and never typed here.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the collection, the deck and the card each page's examples start from
RSpec.describe "Sending Add proxy twice", type: :request do
  let(:card) { create(:mtg_printing, entry: create(:catalog_entry, name: "Lightning Bolt"), finishes: %w[nonfoil foil]).entry }
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:, name: "Izzet Tempo") }
  let(:main) { deck.zone("main") }
  let(:changed) { Deck::Proxy::AddCopy::CHANGED }

  def html = Nokogiri::HTML5(response.body)
  def errors = html.css(".c-field__error").map { it.text.squish }
  def under_quantity = html.css("#proxy_quantity-error").map { it.text.squish }

  # What the page's form would post untouched: where to, and every named control with the value it was drawn with.
  def drawn_form
    form = html.at_css("main form.c-form")
    fields = form.css("input[name]:not([type=submit])").to_h { [ it["name"], it["value"].to_s ] }
    form.css("select[name]").each { fields[it["name"]] = it.at_css("option[selected]")&.[]("value").to_s }
    [ form["action"], fields ]
  end

  # The form of the page as it opens, with a finish and a number filled in; a printing with no finish has no select.
  def opened(finish: "nonfoil", quantity: "2", entry: card)
    get new_deck_zone_proxy_path(deck, "main", entry: entry.external_key)
    action, fields = drawn_form
    fields["proxy[finish]"] = finish if finish
    [ action, fields.merge("proxy[quantity]" => quantity) ]
  end

  def send_form((action, fields)) = post(action, params: fields)

  def shown_in(fields) = fields.select { |name, _value| name.start_with?("proxy[shown]") }

  def proxies(finish: "nonfoil", zone: main, entry: card, of: account)
    of.deck_proxies.where(location_id: zone.id, catalog_entry_id: entry.id, finish:).sum(:quantity)
  end

  def record(finish: "nonfoil", quantity: 1, zone: main, entry: card, to: account)
    Deck::Proxy.add!(account: to, zone:, entry:, finish:, quantity:)
  end

  # Runs the block once, after the request has looked up the zone and before its write begins.
  def before_the_write
    ran = false
    allow(Deck::Proxy).to receive(:transaction).and_wrap_original do |original, *arguments, **options, &block|
      unless ran
        ran = true
        yield
      end
      original.call(*arguments, **options, &block)
    end
  end

  before do
    sign_in_as(user)
    deck
  end

  describe "a second send of one form" do
    it "records once, and the second send is refused (AC-1.1)", :aggregate_failures do
      form = opened

      send_form(form)
      expect(response).to have_http_status(:see_other)
      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(under_quantity).to eq([ changed ])
      expect(errors).to eq([ changed ])
      expect(account.deck_proxies.pluck(:quantity)).to eq([ 2 ])
    end

    it "draws the refused page from the zone now, and its form records once more (AC-1.2)", :aggregate_failures do
      form = opened
      2.times { send_form(form) }

      again = drawn_form
      expect(again.last.values_at("proxy[finish]", "proxy[quantity]")).to eq([ "nonfoil", "2" ])
      expect(shown_in(again.last)).to eq("proxy[shown][nonfoil]" => "2", "proxy[shown][foil]" => "0")

      send_form(again)
      expect(response).to have_http_status(:see_other)
      send_form(again)
      expect(under_quantity).to eq([ changed ])
      expect(proxies).to eq(4)
    end

    it "refuses a page drawn before the row appeared (AC-1.3)", :aggregate_failures do
      form = opened
      record(quantity: 3)

      send_form(form)

      expect(under_quantity).to eq([ changed ])
      expect(proxies).to eq(3)
    end

    it "refuses a page drawn before the row was removed, and records from the redrawn one (AC-1.4)", :aggregate_failures do
      held = record(quantity: 3)
      form = opened
      held.destroy!

      send_form(form)
      expect(under_quantity).to eq([ changed ])
      expect(proxies).to eq(0)

      again = drawn_form
      expect(shown_in(again.last)).to include("proxy[shown][nonfoil]" => "0")
      send_form(again)
      expect(response).to have_http_status(:see_other)
      expect(proxies).to eq(2)
    end

    it "says only the proxy sentence for a count that no longer holds, whatever the number or the cap (AC-1.5)", :aggregate_failures do
      action, fields = opened
      record(quantity: Deck::Proxy::MAX_QUANTITY)

      send_form([ action, fields.merge("proxy[quantity]" => "0") ])
      expect(errors).to eq([ changed ])
      send_form([ action, fields ])
      expect(errors).to eq([ changed ])
      expect(proxies).to eq(Deck::Proxy::MAX_QUANTITY)
    end

    it "keeps the other sentences for a count that holds (AC-1.5)", :aggregate_failures do
      record(quantity: Deck::Proxy::MAX_QUANTITY)
      action, fields = opened(quantity: "1")

      { { "proxy[quantity]" => "0" } => Deck::Proxy::Addition::QUANTITY_SENTENCE,
        { "proxy[finish]" => "" } => Deck::Proxy::CHOOSE_A_FINISH,
        { "proxy[finish]" => "etched" } => Deck::Proxy::FINISH_UNAVAILABLE,
        {} => Deck::Proxy::FULL_MESSAGE }.each do |typed, sentence|
        send_form([ action, fields.merge(typed) ])
        expect(errors).to eq([ sentence ])
      end
      expect(account.deck_proxies.pluck(:quantity)).to eq([ Deck::Proxy::MAX_QUANTITY ])
    end

    it "judges the count as the write reads it (AC-1.6)", :aggregate_failures do
      form = opened
      before_the_write { record(quantity: 2) }

      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(under_quantity).to eq([ changed ])
      expect(proxies).to eq(2)
    end

    it "answers 404 when the deck is removed before the write, though the page showed a count (AC-1.7)", :aggregate_failures do
      record
      form = opened
      before_the_write { deck.remove! }

      send_form(form)

      expect(response).to have_http_status(:not_found)
      expect(account.deck_proxies.count).to eq(0)
    end

    it "carries one count for a printing with no finish, and records once (AC-1.8)", :aggregate_failures do
      plain = create(:mtg_printing, finishes: []).entry
      form = opened(finish: nil, entry: plain)
      expect(shown_in(form.last)).to eq("proxy[shown][no_finish]" => "0")

      send_form(form)
      expect(response).to have_http_status(:see_other)
      send_form(form)

      expect(under_quantity).to eq([ changed ])
      expect(proxies(finish: nil, entry: plain)).to eq(2)
    end
  end

  describe "nothing else is refused" do
    # Everything near the row that is not the row, by what changes.
    def changes_beside_the_row
      other_printing = create(:mtg_printing, entry: create(:catalog_entry, name: "Lightning Bolt", identity: card.identity)).entry
      other_deck = create(:deck, account:, name: "Burn")
      { "the other finish" => -> { record(finish: "foil") },
        "another printing" => -> { record(entry: other_printing) },
        "another zone" => -> { record(zone: deck.zone("sideboard")) },
        "another deck" => -> { record(zone: other_deck.zone("main")) },
        "a copy" => -> { create(:lot, account:, entry: card, finish: "nonfoil") } }
    end

    it "records past a change to another finish, printing, zone or deck, or to the copies (AC-2.1)", :aggregate_failures do
      changes_beside_the_row.each do |what, change|
        form = opened
        change.call

        send_form(form)
        expect(response).to have_http_status(:see_other), "after #{what} changed"
      end
      expect(proxies).to eq(10)
    end

    it "records both finishes sent from one page (AC-2.2)", :aggregate_failures do
      action, fields = opened

      send_form([ action, fields ])
      send_form([ action, fields.merge("proxy[finish]" => "foil") ])

      expect(response).to have_http_status(:see_other)
      expect([ proxies, proxies(finish: "foil") ]).to eq([ 2, 2 ])
    end

    it "joins the same row from a page opened again (AC-2.3)", :aggregate_failures do
      send_form(opened)
      row = account.deck_proxies.sole

      send_form(opened)

      expect(response).to have_http_status(:see_other)
      expect(account.deck_proxies.pluck(:id, :quantity)).to eq([ [ row.id, 4 ] ])
    end

    it "does not check a send that shows nothing for the chosen finish (AC-2.4)", :aggregate_failures do
      action, fields = opened
      silent = fields.except("proxy[shown][nonfoil]")
      bare = silent.except("proxy[shown][foil]")

      [ silent, silent, fields.merge("proxy[shown][nonfoil]" => ""), bare.merge("proxy[shown]" => "9"), bare.merge("proxy[shown][]" => "9") ].each do |sent|
        send_form([ action, sent ])
        expect(response).to have_http_status(:see_other), "sending #{sent.slice("proxy[shown]", "proxy[shown][]", "proxy[shown][nonfoil]")}"
      end
      expect(proxies).to eq(10)
    end

    it "refuses any other value that is not the row's count (AC-2.4)", :aggregate_failures do
      action, fields = opened
      bare = fields.except("proxy[shown][nonfoil]")

      [ { "proxy[shown][nonfoil]" => "00" }, { "proxy[shown][nonfoil]" => " 0" }, { "proxy[shown][nonfoil]" => "1" },
        { "proxy[shown][nonfoil][x]" => "0" }, { "proxy[shown][nonfoil][]" => "0" } ].each do |shown|
        send_form([ action, bare.merge(shown) ])
        expect(errors).to eq([ changed ]), "sending #{shown}"
      end
      expect(proxies).to eq(0)
    end

    it "carries a count for each finish the printing lists now on a refused page (AC-2.5)", :aggregate_failures do
      record(quantity: 2)
      form = opened
      record(quantity: 1)
      MTG::Printing.find_by!(catalog_entry_id: card.id).update!(finishes: %w[foil etched]) # a refresh, with the form open

      send_form(form)
      expect(errors).to eq([ changed ])
      expect(shown_in(drawn_form.last)).to eq("proxy[shown][foil]" => "0", "proxy[shown][etched]" => "0")

      MTG::Printing.find_by!(catalog_entry_id: card.id).update!(finishes: [])
      send_form(form)
      expect(shown_in(drawn_form.last)).to eq("proxy[shown][no_finish]" => "0")
    end

    it "answers 404 for a printing retired since the page was drawn (AC-2.5)", :aggregate_failures do
      form = opened
      card.update!(retired_at: Time.current)

      send_form(form)

      expect(response).to have_http_status(:not_found)
      expect(account.deck_proxies.count).to eq(0)
    end
  end

  describe "in the household collection" do
    let(:members) { household_of_two }
    let(:user) { members.first }
    let(:account) { household_collection_of(user) }

    before { use_household_collection(user) }

    it "records once in the household's deck (AC-1.9)", :aggregate_failures do
      get deck_path(deck)
      form = opened

      send_form(form)
      expect(response).to have_http_status(:see_other)
      send_form(form)

      expect(response).to have_http_status(:unprocessable_content)
      expect(under_quantity).to eq([ changed ])
      expect(drawn_form.last["kind"]).to eq("shared")
      expect(proxies).to eq(2)
    end

    it "answers 404 when the deck moves to the member's own collection before the write (AC-1.7)", :aggregate_failures do
      record
      form = opened
      stamp = Household::Crossing.stamp(user.household_collection)
      before_the_write { Deck::Crossing.new(user:, to: "personal", stamp:, deck_id: deck.location_id).call! }

      send_form(form)

      expect(response).to have_http_status(:not_found)
      expect(user.account.deck_proxies.sum(:quantity)).to eq(1)
      expect(account.deck_proxies.count).to eq(0)
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers

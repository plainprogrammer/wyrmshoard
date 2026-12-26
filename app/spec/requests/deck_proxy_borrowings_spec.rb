require "rails_helper"

# Spec 142 Story 2: "Use a household copy" on a proxy's row menu, GET /decks/:id/proxies/:id/borrowing/new and its POST.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, its member, their deck and the card every example starts from
RSpec.describe "Use a household copy for a proxy", type: :request do
  let(:members) { household_of_two }
  let(:member) { members.last }
  let(:shared) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account, name: "Izzet Tempo") }
  let(:card) { create(:catalog_identity, name: "Lightning Bolt") }
  let(:entry) { printing }
  let!(:proxy) { proxy_of(entry) }

  def html = Nokogiri::HTML5(response.body)
  def set_line(printing) = "#{printing.set.code.upcase} · #{printing.number}"
  def stamp = Household::Crossing.stamp(member.household_collection)
  def field(name) = html.at_css(%(form.c-form input[name="#{name}"]))&.[]("value")

  def printing(identity: card, number: "117", finishes: %w[foil nonfoil])
    create(:mtg_printing, finishes:, entry: create(:catalog_entry, name: identity.name, identity:, number:)).entry
  end

  def proxy_of(entry, quantity: 2, finish: "foil", zone: "main")
    create(:deck_proxy, zone: deck.zone(zone), account: member.account, entry:, finish:, quantity:)
  end

  def household_lot(quantity = 3, entry: self.entry, **attributes)
    create(:lot, account: shared, entry:, quantity:, finish: "foil", **attributes)
  end

  # Everything the write may change, to prove a refusal wrote nothing.
  def held = [ Lot.order(:id).pluck(:id, :location_id, :quantity), Loan.order(:id).pluck(:id), Deck::Proxy.order(:id).pluck(:id, :quantity) ]

  def use(typed, shown = nil, to: proxy, stamp: self.stamp, kind: "personal", direction: "shared", of: deck)
    shown ||= typed.to_h { |id, _| [ id, Lot.find(id).quantity.to_s ] }
    post deck_proxy_borrowing_path(of, to), params: { lots: typed, shown:, kind:, direction:, household_stamp: stamp }.compact
  end

  def row_menu(of = entry)
    row = html.css("tbody tr").find { it.text.include?(set_line(of)) }
    row.css(".c-menu__list .c-menu__item").map { [ it.text.squish, it["href"] ] }
  end

  before { sign_in_as(member) }

  describe "the row menu (AC-2.1)" do
    it "follows spec 070's items", :aggregate_failures do
      household_lot(1, entry: printing(number: "200")) # any printing of the card

      get deck_path(deck)

      expect(row_menu.map(&:first)).to eq([ "Use my copy", "Add a new copy", "Use a household copy", "Change proxy count", "Remove proxy" ])
      expect(row_menu[2].last).to eq(new_deck_proxy_borrowing_path(deck, proxy))
    end

    it "names the finish when the row has proxies of two", :aggregate_failures do
      other = proxy_of(entry, finish: "nonfoil")
      household_lot

      get deck_path(deck)

      expect(row_menu.select { it.first.start_with?("Use a household") })
        .to eq([ [ "Use a household copy for Foil proxy", new_deck_proxy_borrowing_path(deck, proxy) ],
          [ "Use a household copy for Nonfoil proxy", new_deck_proxy_borrowing_path(deck, other) ] ])
    end

    it "is absent with no free household copy of the card", :aggregate_failures do
      household_lot(1, location: create(:deck, account: shared).zone("main"))
      household_lot(1, entry: printing(identity: create(:catalog_identity, name: "Counterspell"), number: "7"))
      loan = create(:loan, member:)
      household_lot(1, location: loan.location)

      get deck_path(deck)

      expect(row_menu.map(&:first)).to eq([ "Use my copy", "Add a new copy", "Change proxy count", "Remove proxy" ])
    end

    it "is absent while households don't show, and the page is a 404", :aggregate_failures do
      loner = create(:user)
      own = create(:deck, account: loner.account)
      mine = create(:deck_proxy, zone: own.zone("main"), account: loner.account, entry:, finish: "foil")
      delete session_path
      sign_in_as(loner)

      get deck_path(own)
      expect(row_menu.map(&:first)).to eq([ "Use my copy", "Add a new copy", "Change proxy count", "Remove proxy" ])

      get new_deck_proxy_borrowing_path(own, mine)
      expect(response).to have_http_status(:not_found)
    end

    it "is absent in a household session, and the page and the write are 404", :aggregate_failures do
      household_lot
      theirs = create(:deck, account: shared)
      their_proxy = create(:deck_proxy, zone: theirs.zone("main"), account: shared, entry:, finish: "foil")
      use_household_collection(member)

      get deck_path(theirs)
      expect(row_menu.map(&:last)).not_to include(new_deck_proxy_borrowing_path(theirs, their_proxy))

      get new_deck_proxy_borrowing_path(theirs, their_proxy)
      expect(response).to have_http_status(:not_found)
      before = held
      use({ shared.lots.sole.id => "1" }, to: their_proxy, of: theirs, kind: "shared", direction: "personal")
      expect(response).to have_http_status(:not_found)
      expect(held).to eq(before)
    end

    it "asks the household once however many proxy rows the page has" do
      household_lot
      get deck_path(deck)
      one = count_queries { get deck_path(deck) }
      5.times { |n| proxy_of(printing(identity: create(:catalog_identity, name: "Card #{n}"), number: (300 + n).to_s), zone: "sideboard") }
      get deck_path(deck)

      expect(count_queries { get deck_path(deck) }).to eq(one)
    end
  end

  describe "the page (AC-2.2)" do
    it "lists the household's free lots under This printing and Other printings", :aggregate_failures do
      other = household_lot(1, entry: printing(number: "200"))
      mine = household_lot(2, location: create(:location, account: shared, name: "Binder"))
      create(:lot, account: member.account, entry:, finish: "foil")

      get new_deck_proxy_borrowing_path(deck, proxy)

      expect(response).to have_http_status(:ok)
      expect(html.at_css("title").text).to eq("Use a household copy of Lightning Bolt · Wyrm's Hoard")
      expect(html.at_css("main h1").text.squish).to eq("Use a household copy of Lightning Bolt")
      expect(html.at_css(".c-pagehead__stats").text.squish).to eq("Replaces 2 proxies in Izzet Tempo › Main · #{set_line(entry)}, Foil")
      expect(html.css(".c-pick__group").map(&:text)).to eq([ "This printing", "Other printings" ])
      expect(html.css(".c-pick__lot input[type=number]").map { it["id"] }).to eq([ "lot_#{mine.id}", "lot_#{other.id}" ])
      expect(html.at_css("label[for='lot_#{mine.id}']").text.squish).to eq("#{set_line(entry)} Foil, Binder, ×2 free")
      expect([ field("kind"), field("direction"), field("household_stamp") ]).to eq([ "personal", "shared", stamp ])
      expect(html.at_css("form.c-form")["action"]).to eq(deck_proxy_borrowing_path(deck, proxy))
      expect(html.at_css("form.c-form input[type=submit]")["value"]).to eq("Use these copies")
      expect(html.at_css("form.c-form a.c-btn--secondary")["href"]).to eq(deck_path(deck))
    end

    it "writes a price paid in the household's currency" do
      shared.update!(currency: "GBP")
      lot = household_lot(price_paid_cents: 125)

      get new_deck_proxy_borrowing_path(deck, proxy)

      expect(html.at_css("label[for='lot_#{lot.id}']").text).to include("paid £1.25")
    end

    it "says the household has no free copy, with no form" do
      get new_deck_proxy_borrowing_path(deck, proxy)

      expect(html.at_css(".c-empty").text.squish).to eq("The household collection has no free copy of Lightning Bolt to use.")
    end
  end

  describe "using the copies (AC-2.3, AC-2.4)" do
    it "lowers a proxy of 2 by 1 and borrows the copy", :aggregate_failures do
      lot = household_lot

      use({ lot.id => "1" })

      expect(response).to redirect_to(deck_path(deck))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Borrowed 1 × Lightning Bolt (#{set_line(entry)}) for Izzet Tempo › Main.")
      expect(proxy.reload.quantity).to eq(1)
      expect(Loan.copies_of(Loan.linked(owner: member.account, zones: [ deck.zone("main").id ]))).to eq(1)
    end

    it "removes the proxy when 2 are used", :aggregate_failures do
      lot = household_lot

      use({ lot.id => "2" })

      expect(Deck::Proxy.exists?(proxy.id)).to be(false)
      expect(shared.lots.borrowed.sum(:quantity)).to eq(2)
      expect(lot.reload.quantity).to eq(1)
    end

    it "refuses with spec 070's sentences, changing nothing", :aggregate_failures do
      lot = household_lot
      before = held

      use({ lot.id => "3" })
      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("#replacement-error").text).to eq("Enter a number from 1 to 2.")

      use({ lot.id => "1" }, { lot.id => "9" })
      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("#replacement-error").text).to eq("Those copies changed. Check the numbers and try again.")
      expect([ field("direction"), field("household_stamp"), field("shown[#{lot.id}]") ]).to eq([ "shared", stamp, "3" ])
      expect(held).to eq(before)

      lot.update!(location: create(:deck, account: shared).zone("main"))
      use({ lot.id => "1" }, { lot.id => "3" })
      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("#replacement-error").text).to eq("Those copies changed. Check the numbers and try again.")
      expect(shared.loans).to be_empty
    end
  end

  describe "what isn't the member's (AC-8.1, AC-8.3, AC-8.6)" do
    let(:lot) { household_lot }

    before { lot }

    it "is a 404 for another account's deck or proxy, the household's included", :aggregate_failures do
      theirs = create(:deck, account: members.first.account)
      their_proxy = create(:deck_proxy, zone: theirs.zone("main"), account: members.first.account, entry:, finish: "foil")
      house = create(:deck, account: shared)
      house_proxy = create(:deck_proxy, zone: house.zone("main"), account: shared, entry:, finish: "foil")
      before = held

      [ [ theirs, their_proxy ], [ deck, their_proxy ], [ house, house_proxy ], [ deck, house_proxy ] ].each do |of, to|
        get new_deck_proxy_borrowing_path(of, to)
        expect(response).to have_http_status(:not_found)
        use({ lot.id => "1" }, of:, to:)
        expect(response).to have_http_status(:not_found)
      end
      expect(held).to eq(before)
    end

    it "is a 404 with no direction, or another than shared", :aggregate_failures do
      before = held

      [ nil, "personal" ].each do |direction|
        use({ lot.id => "1" }, direction:)
        expect(response).to have_http_status(:not_found)
      end
      expect(held).to eq(before)
    end

    it "lands a stale stamp with the reload line", :aggregate_failures do
      before = held

      use({ lot.id => "1" }, stamp: "0" * 64)

      expect(response).to redirect_to(decks_path)
      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq("Nothing was changed. Reload the page and try again.")
      expect(held).to eq(before)
    end

    it "refuses a page drawn for the other collection", :aggregate_failures do
      use_household_collection(member)
      before = held

      use({ lot.id => "1" })

      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq("Nothing was changed. This page was for your collection, and you're now in the household collection.")
      expect(held).to eq(before)
    end

    it "writes nothing for a member who has left since the page was drawn (AC-8.2)", :aggregate_failures do
      drawn = stamp
      expect(Household::Leaving.new(user: member).leave!).to eq(:left)
      before = held

      use({ lot.id => "1" }, stamp: drawn)

      expect(response).to have_http_status(:not_found) # households no longer show, so the page is no page of theirs
      expect(held).to eq(before)
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers

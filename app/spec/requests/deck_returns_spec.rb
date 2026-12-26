require "rails_helper"

# Spec 142 Story 5: "Return to the household…" on a deck row's menu, GET /decks/:id/zones/:zone/returns/new and its POST.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, its member, their deck and the card every example starts from
RSpec.describe "Return borrowed copies from a deck", type: :request do
  let(:members) { household_of_two }
  let(:member) { members.last }
  let(:shared) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account, name: "Izzet Tempo") }
  let(:entry) { printing }
  let(:binder) { create(:location, account: shared, name: "Binder") }

  def html = Nokogiri::HTML5(response.body)
  def set_line(printing) = "#{printing.set.code.upcase} · #{printing.number}"
  def stamp = Household::Crossing.stamp(member.household_collection)
  def field(name) = html.at_css(%(form.c-form input[name="#{name}"]))&.[]("value")

  def printing(name: "Lightning Bolt", number: "117")
    create(:mtg_printing, finishes: %w[foil nonfoil], entry: create(:catalog_entry, name:, number:)).entry
  end

  # Borrows +count+ of a household lot of +quantity+ for a zone of the member's deck, and gives the borrowed lot.
  def borrow(count = 2, quantity: count, entry: self.entry, zone: "main", location: binder, finish: "foil")
    source = create(:lot, account: shared, entry:, location:, finish:, quantity:)
    before = shared.lots.borrowed.ids
    Loan::Borrowing.new(household: shared, borrower: member, zone: deck.zone(zone), picks: [ [ source, count ] ]).call!
    shared.lots.borrowed.where.not(id: before).sole
  end

  # Everything the write may change, to prove a refusal wrote nothing.
  def held = [ Lot.order(:id).pluck(:id, :location_id, :quantity), Loan.order(:id).pluck(:id), Location.order(:id).pluck(:id) ]

  def give_back(typed, zone: "main", entry: self.entry, of: deck, stamp: self.stamp, kind: "personal", direction: "shared")
    post deck_zone_returns_path(of, zone), params: { entry: entry.external_key, lots: typed, kind:, direction:, household_stamp: stamp }.compact
  end

  def page_of(zone: "main", entry: self.entry, of: deck) = get(new_deck_zone_return_path(of, zone, entry: entry.external_key))

  def row_menu(of = entry)
    row = html.css("tbody tr").find { it.text.include?(set_line(of)) }
    row.css(".c-menu__list .c-menu__item").map { [ it.text.squish, it["href"] ] }
  end

  before { sign_in_as(member) }

  describe "the row menu (AC-5.1)" do
    it "offers a row of borrowed copies only the return", :aggregate_failures do
      borrow(2)

      get deck_path(deck)

      expect(row_menu).to eq([ [ "Return to the household…", new_deck_zone_return_path(deck, "main", entry: entry.external_key) ] ])
      expect(html.at_css("tbody tr .c-menu__sep")).to be_nil
      expect(html.at_css("tbody tr .c-menu summary")["aria-label"]).to eq("Actions for Lightning Bolt #{set_line(entry)}")
    end

    it "names the zone the row is in" do
      borrow(1, zone: "sideboard")

      get deck_path(deck)

      expect(row_menu).to eq([ [ "Return to the household…", new_deck_zone_return_path(deck, "sideboard", entry: entry.external_key) ] ])
    end

    it "comes after a proxy's items, before Remove" do
      create(:deck_proxy, zone: deck.zone("main"), account: member.account, entry:, finish: "foil")
      borrow(1)

      get deck_path(deck)

      expect(row_menu.map(&:first)).to eq([ "Use my copy", "Add a new copy", "Change proxy count", "Return to the household…", "Remove proxy" ])
    end

    it "is absent from a row with nothing borrowed", :aggregate_failures do
      create(:lot, account: member.account, entry:, location: deck.zone("main"))
      borrow(1, entry: printing(name: "Counterspell", number: "7"))

      get deck_path(deck)

      expect(row_menu).to eq([])
    end
  end

  describe "the page (AC-5.1)" do
    it "lists the borrowed lots of that printing in that zone, prefilled with all", :aggregate_failures do
      shared.update!(currency: "EUR")
      (foil = borrow(2)).update!(condition: "near_mint", price_paid_cents: 125)
      nonfoil = borrow(1, location: nil, finish: "nonfoil")
      borrow(1, zone: "sideboard")

      page_of

      expect(response).to have_http_status(:ok)
      expect(html.at_css("h1").text.squish).to eq("Return Lightning Bolt to the household")
      expect(html.at_css(".c-pagehead__stats").text.squish).to eq("From Izzet Tempo › Main · #{set_line(entry)}")
      expect(html.css(".c-pick__label").map { it.text.squish }).to contain_exactly(
        "#{set_line(entry)} Foil, Near mint, paid €1.25, from Binder, ×2 borrowed",
        "#{set_line(entry)} Nonfoil, from no location, ×1 borrowed")
      expect([ field("lots[#{foil.id}]"), field("lots[#{nonfoil.id}]") ]).to eq([ "2", "1" ])
      expect([ field("kind"), field("direction"), field("household_stamp") ]).to eq([ "personal", "shared", stamp ])
      expect(html.at_css("form.c-form input[type=submit]")["value"]).to eq("Return to the household")
      expect(html.at_css("form.c-form a.c-btn--secondary")["href"]).to eq(deck_path(deck))
    end
  end

  describe "returning (AC-5.2)" do
    it "puts 1 of 2 back in its place, merged, and says so", :aggregate_failures do
      borrowed = borrow(2, quantity: 3)

      give_back({ borrowed.id => "1" })

      expect(response).to redirect_to(deck_path(deck))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Returned 1 × Lightning Bolt (#{set_line(entry)}) to the household collection.")
      expect(borrowed.reload.quantity).to eq(1)
      expect(shared.lots.where(location: binder).sole.quantity).to eq(2)
    end

    it "returns to no location when the place has been removed", :aggregate_failures do
      borrowed = borrow(2)
      binder.destroy!

      give_back({ borrowed.id => "2" })

      expect(response).to redirect_to(deck_path(deck))
      expect(shared.lots.sole).to have_attributes(location_id: nil, quantity: 2)
      expect(Loan.where(account: shared)).to be_empty
    end
  end

  describe "refusals (AC-5.4)" do
    let(:borrowed) { borrow(2) }

    before { borrowed }

    it "answers 422 \"Choose from 1 to 2 copies.\" over the lot's quantity, keeping what was typed", :aggregate_failures do
      before = held

      give_back({ borrowed.id => "3" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("#lot_#{borrowed.id}-error").text).to eq("Choose from 1 to 2 copies.")
      expect(field("lots[#{borrowed.id}]")).to eq("3")
      expect(html.at_css("#lot_#{borrowed.id}")["aria-describedby"]).to eq("lot_#{borrowed.id}-error")
      expect(held).to eq(before)
    end

    it "answers 422 when nothing is asked for", :aggregate_failures do
      before = held

      give_back({ borrowed.id => "0" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("#return-error").text).to eq("Choose from 1 to 2 copies.")
      expect(held).to eq(before)
    end

    it "answers 422 when the lot at the source would pass 9,999", :aggregate_failures do
      create(:lot, account: shared, entry:, location: binder, finish: "foil", quantity: Lot::MAX_QUANTITY)
      before = held

      give_back({ borrowed.id => "1" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css("#lot_#{borrowed.id}-error").text).to eq("One lot can hold at most 9,999 copies.")
      expect(held).to eq(before)
    end

    it "changes neither when it fails part way (AC-8.5)", :aggregate_failures do
      # The emptied loan location's removal is the last write, after the source lot and the borrowed one.
      ActiveRecord::Base.connection.execute("CREATE TRIGGER fail_loan_location BEFORE DELETE ON locations BEGIN SELECT RAISE(ABORT, 'forced'); END")
      before = held

      expect { give_back({ borrowed.id => "2" }) }.to raise_error(ActiveRecord::StatementInvalid, /forced/)

      expect(held).to eq(before)
    end
  end

  it "shows the copies no more after the household's Mark returned (AC-5.3)", :aggregate_failures do
    borrowed = borrow(2)
    use_household_collection(member)
    post lot_marked_return_path(borrowed), params: { return: { copies: "2" }, **drawn_for_household }
    use_own_collection(member)

    get deck_path(deck)

    expect(html.text).not_to include("Borrowed")
    expect(html.css(".c-menu__item").map { it.text.squish }).not_to include("Return to the household…")

    page_of
    expect(response).to have_http_status(:not_found)
  end

  describe "what isn't the member's (AC-8.1 to AC-8.6)" do
    let(:borrowed) { borrow(2) }

    before { borrowed }

    def expect_not_found(**target)
      page_of(**target)
      expect(response).to have_http_status(:not_found)
      give_back({ borrowed.id => "1" }, **target)
      expect(response).to have_http_status(:not_found)
    end

    it "is a 404 with no borrowed lot of the printing left there", :aggregate_failures do
      before = held

      expect_not_found(zone: "sideboard")
      expect_not_found(entry: printing(name: "Counterspell", number: "7"))
      expect(held).to eq(before)
    end

    it "is a 404 for another member's deck, a household deck, an unknown zone and a zone's id as the deck", :aggregate_failures do
      before = held

      expect_not_found(of: create(:deck, account: members.first.account))
      expect_not_found(of: create(:deck, account: shared))
      expect_not_found(zone: "nowhere")
      post deck_zone_returns_path(deck.zone("main").id, "main"),
        params: { entry: entry.external_key, lots: { borrowed.id => "1" }, kind: "personal", direction: "shared", household_stamp: stamp }
      expect(response).to have_http_status(:not_found)
      expect(Lot.find(borrowed.id).quantity).to eq(2)
      expect(shared.loans.count).to eq(1)
    end

    it "is a 404 for a member who is not the borrower (AC-8.4)", :aggregate_failures do
      owner = members.first
      reset!
      sign_in_as(owner)
      before = held

      page_of
      expect(response).to have_http_status(:not_found)
      give_back({ borrowed.id => "1" }, stamp: Household::Crossing.stamp(owner.household_collection))
      expect(response).to have_http_status(:not_found)
      expect(held).to eq(before)
    end

    it "is a 404 in the household collection", :aggregate_failures do
      use_household_collection(member)
      before = held

      page_of
      expect(response).to have_http_status(:not_found)
      give_back({ borrowed.id => "1" }, kind: "shared", direction: "personal")
      expect(response).to have_http_status(:not_found)
      expect(held).to eq(before)
    end

    it "is a 404 with no direction, or another than shared", :aggregate_failures do
      before = held

      [ nil, "personal" ].each do |direction|
        give_back({ borrowed.id => "1" }, direction:)
        expect(response).to have_http_status(:not_found)
      end
      expect(held).to eq(before)
    end

    it "refuses a page drawn for the other collection (AC-8.3)", :aggregate_failures do
      use_household_collection(member)
      before = held

      give_back({ borrowed.id => "1" })

      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq("Nothing was changed. This page was for your collection, and you're now in the household collection.")
      expect(held).to eq(before)
    end

    it "lands a stale stamp with the reload line (AC-8.6)", :aggregate_failures do
      before = held

      [ "0" * 64, nil ].each do |stale|
        give_back({ borrowed.id => "1" }, stamp: stale)

        expect(response).to redirect_to(decks_path)
        expect(response).to have_http_status(:see_other)
        expect(flash[:alert]).to eq("Nothing was changed. Reload the page and try again.")
      end
      expect(held).to eq(before)
    end

    it "writes nothing for a member who has left since the page was drawn (AC-8.2)", :aggregate_failures do
      drawn = stamp
      expect(Household::Leaving.new(user: member).leave!).to eq(:left)
      before = held

      give_back({ borrowed.id => "1" }, stamp: drawn)

      expect(response).to have_http_status(:not_found) # households no longer show, so the page is no page of theirs
      expect(held).to eq(before)
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers

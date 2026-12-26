require "rails_helper"

# Spec 142 Story 1: borrowing from Add to deck, and Story 8's refusals of it.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, its member, their deck and the card every example starts from
RSpec.describe "Borrow from Add to deck", type: :request do
  let(:members) { household_of_two }
  let(:member) { members.last }
  let(:shared) { household_collection_of(member) }
  let(:card) { create(:mtg_printing, entry: create(:catalog_entry, name: "Sol Ring"), finishes: %w[nonfoil foil]).entry }
  let(:binder) { create(:location, account: shared, name: "Binder") }
  let(:deck) { create(:deck, account: member.account, name: "Izzet Tempo") }

  def html = Nokogiri::HTML5(response.body)
  def set_line(entry) = ApplicationController.helpers.set_number(entry)
  def labels = html.css("fieldset.c-pick label.c-check").map { it.text.squish }
  def values = html.css("fieldset.c-pick input[type=radio]").map { it["value"] }
  def field(name) = html.at_css(%(form.c-form input[name="#{name}"]))&.[]("value")
  def stamp(user = member) = Household::Crossing.stamp(user.household_collection)

  # Everything a borrow may write, in both collections, to prove a refusal wrote nothing.
  def held = [ Lot.order(:id).pluck(:id, :account_id, :location_id, :quantity), Loan.order(:id).pluck(:id), Location.loans.order(:id).pluck(:id) ]

  def household_lot(quantity, location: binder, entry: card, **attributes)
    create(:lot, account: shared, entry:, location:, quantity:, **attributes)
  end

  # Three free household copies: 2 in Binder and 1 with no location.
  def three_free
    household_lot(2)
    household_lot(1, location: nil)
  end

  def open_page(**address) = get(new_catalog_entry_deck_addition_path(card, **address))

  # What the Add to deck form sends for the household choice; a nil leaves its field out.
  def borrow(quantity = "1", zone_id: deck.zone("main").id, stamp: self.stamp, kind: "personal", direction: "shared", address: {})
    post catalog_entry_deck_additions_path(card, **address),
      params: { zone_id:, use: "household", quantity:, kind:, direction:, household_stamp: stamp }.compact
  end

  def expect_refused(sentence, under:)
    expect(response).to have_http_status(:unprocessable_content)
    expect(html.at_css("#deck_addition_#{under}-error").text.squish).to eq(sentence)
  end

  before { sign_in_as(member) }

  describe "the choice (AC-1.1, AC-1.2)" do
    before { deck }

    it "reads \"Borrow from the household collection\" with the free copies and their places, after My copies", :aggregate_failures do
      three_free
      create(:lot, account: member.account, entry: card, quantity: 1)

      open_page

      expect(values).to eq(%w[copies household proxy:nonfoil proxy:foil])
      expect(labels[1]).to eq("Borrow from the household collection (3 free: 1 with no location, 2 in Binder)")
      expect(html.css("fieldset.c-pick input[checked]")).to be_empty
    end

    it "is absent with no free household copy, none of them in a zone or on loan counted", :aggregate_failures do
      zoned = create(:deck, account: shared).zone("main")
      household_lot(1, location: zoned)
      loan = create(:loan, member:)
      household_lot(1, location: loan.location)

      open_page

      expect(response).to have_http_status(:ok)
      expect(values).to eq(%w[proxy:nonfoil proxy:foil])
    end

    it "is absent in a household session", :aggregate_failures do
      three_free
      create(:deck, account: shared)
      use_household_collection(member)

      open_page

      expect(values.first).to eq("copies")
      expect(values).not_to include("household")
      expect([ field("direction"), field("household_stamp") ]).to eq([ nil, nil ])
    end

    it "is absent, with no direction or stamp, while households don't show", :aggregate_failures do
      loner = create(:user)
      create(:deck, account: loner.account)
      delete session_path
      sign_in_as(loner)

      open_page

      expect(values).to eq(%w[proxy:nonfoil proxy:foil])
      expect([ field("direction"), field("household_stamp") ]).to eq([ nil, nil ])
    end

    it "carries direction and household_stamp on the form while households show", :aggregate_failures do
      open_page # nothing free: the form carries them for every choice it sends

      expect([ field("kind"), field("direction"), field("household_stamp") ]).to eq([ "personal", "shared", stamp ])
    end
  end

  describe "borrowing (AC-1.3)" do
    it "takes in take order, the shown printing first, and says so", :aggregate_failures do
      older = create(:mtg_printing, entry: create(:catalog_entry, name: "Sol Ring", identity: card.identity, released_on: Date.new(1999, 1, 1)),
        finishes: %w[nonfoil]).entry
      other = household_lot(2, entry: older)
      mine = household_lot(1, location: nil)

      borrow("2")

      expect(response).to redirect_to(catalog_entry_path(card))
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Borrowed 2 × Sol Ring (#{set_line(card)}) for Izzet Tempo › Main.")
      expect(Lot.exists?(mine.id)).to be(false)
      expect(other.reload.quantity).to eq(1)
      expect(shared.lots.borrowed.map { [ it.location.label, it.quantity ] }).to eq([ [ "Borrowed by Sam", 1 ] ] * 2)
      expect(Loan.copies_of(Loan.linked(owner: member.account, zones: [ deck.zone("main").id ]))).to eq(2)
      expect(member.account.lots).to be_empty
    end

    it "keeps the collection mark and leaves the other copy free", :aggregate_failures do
      three_free

      borrow("2", address: { from: "collection" })

      expect(response).to redirect_to(catalog_entry_path(card, from: "collection"))
      expect(shared.lots.free.sum(:quantity)).to eq(1)
    end
  end

  describe "refusals (AC-1.4, AC-1.6)" do
    before { deck }

    it "answers 422 \"Enter a number from 1 to 3.\" for 0, 4 and x, changing nothing", :aggregate_failures do
      three_free
      before = held

      %w[0 4 x].each do |quantity|
        borrow(quantity)

        expect_refused("Enter a number from 1 to 3.", under: "quantity")
        expect(html.at_css("input[value=household]")["checked"]).to be_present
        expect([ field("direction"), field("household_stamp") ]).to eq([ "shared", stamp ])
      end
      expect(held).to eq(before)
    end

    it "answers 422 with the household's sentence when none is left", :aggregate_failures do
      before = held

      borrow

      expect_refused("The household collection has no free copy of Sol Ring to use.", under: "use")
      expect(held).to eq(before)
    end

    it "gives the second borrow of the last copy the refusal", :aggregate_failures do
      household_lot(1)

      borrow
      borrow

      expect_refused("The household collection has no free copy of Sol Ring to use.", under: "use")
      expect(shared.lots.borrowed.sum(:quantity)).to eq(1)
    end

    it "answers 422 with the cap's sentence past 9,999 borrowed of one identity", :aggregate_failures do
      loan = create(:loan, member:)
      household_lot(Lot::MAX_QUANTITY, location: loan.location)
      household_lot(1)
      before = held

      borrow

      expect_refused(Lot::FULL_MESSAGE, under: "base")
      expect(held).to eq(before)
    end

    it "asks for a lot the catalog no longer offers to be edited first", :aggregate_failures do
      household_lot(1).update_columns(finish: "etched")

      borrow

      expect_refused("Nothing changed. Sol Ring (#{set_line(card)}) can't be moved until it is edited.", under: "base")
      expect(shared.lots.borrowed).to be_empty
    end
  end

  describe "what isn't the member's to borrow with (AC-8.1 to AC-8.6)" do
    before do
      deck
      household_lot(1)
    end

    def expect_reload_and_nothing_written(before)
      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(catalog_entry_path(card))
      expect(flash[:alert]).to eq("Nothing was changed. Reload the page and try again.")
      expect(held).to eq(before)
    end

    it "is a 404 for a zone of another account, the household's included", :aggregate_failures do
      before = held

      [ create(:deck).zone("main"), create(:deck, account: shared).zone("main"), create(:deck, account: members.first.account).zone("main") ].each do |zone|
        borrow(zone_id: zone.id)

        expect(response).to have_http_status(:not_found)
      end
      expect(held).to eq(before)
    end

    it "is a 404 with no direction, or another than shared", :aggregate_failures do
      before = held

      [ nil, "personal" ].each do |direction|
        borrow(direction:)

        expect(response).to have_http_status(:not_found)
      end
      expect(held).to eq(before)
    end

    it "writes nothing for a member who has left since the page was drawn (AC-8.2)" do
      open_page
      drawn = field("household_stamp")
      expect(Household::Leaving.new(user: member).leave!).to eq(:left)
      before = held

      borrow(stamp: drawn)

      expect_reload_and_nothing_written(before)
    end

    it "refuses a borrow drawn for the other collection (AC-8.3)", :aggregate_failures do
      use_household_collection(member)
      before = held

      borrow

      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq("Nothing was changed. This page was for your collection, and you're now in the household collection.")
      expect(held).to eq(before)
    end

    it "reads the reload line for a stale stamp and for none (AC-8.6)", :aggregate_failures do
      before = held

      [ "0" * 64, nil ].each do |stale|
        borrow(stamp: stale)

        expect_reload_and_nothing_written(before)
      end
    end

    it "changes neither collection when it fails part way (AC-8.5)", :aggregate_failures do
      # The source lot's removal is the last write, after the loan, its location and the borrowed lot.
      ActiveRecord::Base.connection.execute("CREATE TRIGGER fail_source_delete BEFORE DELETE ON lots BEGIN SELECT RAISE(ABORT, 'forced'); END")
      before = held

      expect { borrow }.to raise_error(ActiveRecord::StatementInvalid, /forced/)

      expect(held).to eq(before)
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers

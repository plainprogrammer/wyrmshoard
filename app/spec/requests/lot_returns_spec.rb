require "rails_helper"

# Spec 142 Story 5: "Mark returned", which any member does from the household collection, and Story 8's refusals of it.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, its two members and the card every example starts from
RSpec.describe "Mark returned", type: :request do
  let(:members) { household_of_two }
  let(:owner) { members.first }
  let(:borrower) { members.last }
  let(:shared) { household_collection_of(borrower) }
  let(:card) { create(:mtg_printing, entry: create(:catalog_entry, name: "Sol Ring")).entry }
  let(:binder) { create(:location, account: shared, name: "Binder") }

  def html = Nokogiri::HTML5(response.body)
  def shown = "Sol Ring (#{card.set.code.upcase} · #{card.number})"
  def held = shared.lots.reload.map { [ it.location&.label, it.quantity ] }

  # Lends +count+ of +of+ copies kept in Binder to the borrower, and answers the borrowed lot.
  def borrowed(count = 2, of: 2)
    deck = create(:deck, account: borrower.account, name: "Secret Brew")
    lot = create(:lot, account: shared, entry: card, quantity: of, location: binder, finish: "nonfoil")
    Loan::Borrowing.new(household: shared, borrower:, zone: deck.zone("main"), picks: [ [ lot, count ] ]).call!
    shared.lots.borrowed.sole
  end

  def work_in_the_household(user)
    sign_in_as(user)
    use_household_collection(user)
  end

  def mark_returned(lot, copies, **params)
    post lot_marked_return_path(lot, from: "collection"), params: { return: { copies: }, **drawn_for_household, **params }
  end

  describe "by any member of the household (AC-5.3)" do
    before { work_in_the_household(owner) }

    it "asks how many, all prefilled", :aggregate_failures do
      lot = borrowed

      get new_lot_marked_return_path(lot, from: "collection")

      expect(response).to have_http_status(:ok)
      field = html.at_css("input[name='return[copies]']")
      expect([ field["value"], field["max"] ]).to eq([ "2", "2" ])
      expect(html.at_css("main h1").text.squish).to eq("Mark copies of #{shown} returned")
      expect(html.at_css(".c-pagehead__stats").text.squish).to include("Borrowed by Sam · ×2")
      expect(html.at_css("form[action*='/return'] input[type=submit]")["value"]).to eq("Mark returned")
      expect(response.body).not_to include("Secret Brew")
    end

    it "returns, and lands on the card with the line", :aggregate_failures do
      lot = borrowed(2, of: 3)

      mark_returned(lot, "1")

      expect(response).to redirect_to(catalog_entry_path(card, from: "collection"))
      expect(flash[:notice]).to eq("Returned 1 × #{shown} to the household collection.")
      expect(held).to contain_exactly([ "Binder", 2 ], [ "Borrowed by Sam", 1 ])
    end

    it "removes the loan with its last copy", :aggregate_failures do
      mark_returned(borrowed, "2")

      expect(held).to eq([ [ "Binder", 2 ] ])
      expect([ shared.loans.count, shared.locations.loans.count ]).to eq([ 0, 0 ])
    end

    it "refuses a count out of range with a 422 and changes nothing (AC-5.4)", :aggregate_failures do
      lot = borrowed

      [ "0", "3", "x", "" ].each do |copies|
        mark_returned(lot, copies)

        expect(response).to have_http_status(:unprocessable_content), copies.inspect
        expect(html.css(".c-field__error").map { it.text.squish }).to eq([ "Choose from 1 to 2 copies." ])
      end
      expect(held).to eq([ [ "Borrowed by Sam", 2 ] ])
    end

    it "refuses a source lot that would pass 9,999 with the cap's sentence (AC-5.4)", :aggregate_failures do
      lot = borrowed
      create(:lot, account: shared, entry: card, quantity: Lot::MAX_QUANTITY, location: binder, finish: "nonfoil")

      mark_returned(lot, "1")

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.css(".c-field__error").map { it.text.squish }).to eq([ Lot::FULL_MESSAGE ])
      expect(held).to contain_exactly([ "Binder", Lot::MAX_QUANTITY ], [ "Borrowed by Sam", 2 ])
    end
  end

  describe "a lot that isn't the household's borrowed one (AC-8.1)" do
    def expect_not_found(lot)
      get new_lot_marked_return_path(lot)
      expect(response).to have_http_status(:not_found)
      mark_returned(lot, "1", kind: Session.sole.shared_collection ? "shared" : "personal")
      expect(response).to have_http_status(:not_found)
      expect(lot.reload.quantity).to eq(lot.quantity)
    end

    it "is a 404 for a household lot that isn't borrowed", :aggregate_failures do
      work_in_the_household(owner)

      expect_not_found(create(:lot, account: shared, entry: card, location: binder))
    end

    it "is a 404 for a lot of the member's own collection", :aggregate_failures do
      sign_in_as(owner)

      expect_not_found(create(:lot, account: owner.account, entry: card))
    end

    it "is a 404 for another household's borrowed lot", :aggregate_failures do
      loan = create(:loan, :unlinked)
      theirs = create(:lot, account: loan.account, entry: card, location: loan.location)
      work_in_the_household(owner)

      expect_not_found(theirs)
      expect(loan.account.loans.count).to eq(1)
    end

    it "is a 404 in the borrower's own collection, which holds no borrowed lot", :aggregate_failures do
      lot = borrowed
      sign_in_as(borrower)

      expect_not_found(lot)
    end
  end

  it "refuses a page drawn for the household collection once the session left it (AC-8.3)", :aggregate_failures do
    lot = borrowed
    work_in_the_household(owner)
    get new_lot_marked_return_path(lot)
    use_own_collection(owner)

    mark_returned(lot, "1")

    expect(response).to have_http_status(:see_other)
    expect(flash[:alert]).to eq("Nothing was changed. This page was for the household collection, and you're now in your collection.")
    expect(held).to eq([ [ "Borrowed by Sam", 2 ] ])
  end

  it "lands a refused page on the card when the browser says it came from the return page", :aggregate_failures do
    lot = borrowed
    work_in_the_household(owner)

    post lot_marked_return_path(lot), params: { return: { copies: "1" } }, headers: { "Referer" => new_lot_marked_return_url(lot, from: "collection") }

    expect(response).to redirect_to(catalog_entry_path(card, from: "collection"))
    expect(flash[:alert]).to eq(DrawnForCollection::RELOAD)
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers

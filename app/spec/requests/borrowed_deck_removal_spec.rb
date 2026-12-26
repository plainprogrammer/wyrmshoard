require "rails_helper"

# Spec 142 decision 12, AC-5.5, AC-5.6, AC-8.5 to AC-8.7: removing a deck that borrows, and changing its format. Both forms
# write across the two collections while households show.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, its member, their deck and the card every example starts from
RSpec.describe "Removing a deck with borrowed copies, and changing its format", type: :request do
  let(:members) { household_of_two }
  let(:member) { members.last }
  let(:shared) { household_collection_of(member) }
  let(:deck) { create(:deck, account: member.account, name: "Izzet Tempo", format: "commander") }
  let(:entry) { create(:mtg_printing, entry: create(:catalog_entry, name: "Sol Ring")).entry }
  let(:binder) { create(:location, account: shared, name: "Binder") }
  let(:reload_line) { "Nothing was changed. Reload the page and try again." }

  def html = Nokogiri::HTML5(response.body)
  def stamp = Household::Crossing.stamp(member.household_collection)
  def lend(quantity, zone: "main", location: binder, entry: self.entry) = lend_to_zone(member, deck, zone, entry:, quantity:, location:)
  def fields(form) = form.css("input[type=hidden]").to_h { [ it["name"], it["value"] ] }.slice("kind", "direction", "household_stamp", "borrowed_shown")
  def removal_form(of = deck) = html.at_css(%(.c-confirm form[action="#{deck_path(of)}"]))
  def format_form(of = deck) = html.at_css(%(form.c-form[action="#{deck_format_path(of)}"]))
  def question = html.at_css(".c-confirm p").text.squish

  # Everything the two writes may change, to prove a refusal wrote nothing.
  def held
    [ Lot.order(:id).pluck(:id, :account_id, :location_id, :quantity), Loan.order(:id).pluck(:id, :zone_id, :borrower_id),
      Location.order(:id).pluck(:id, :zone, :name), Deck.order(:id).pluck(:id, :format), Deck::Proxy.order(:id).pluck(:id, :location_id, :quantity) ]
  end

  def across(kind:, direction:, stamp:, shown:) = { kind:, direction:, household_stamp: stamp, borrowed_shown: shown }.compact

  def remove(shown:, of: deck, stamp: self.stamp, kind: "personal", direction: "shared")
    delete deck_path(of), params: across(kind:, direction:, stamp:, shown:)
  end

  def reformat(format = "mtg/modern", shown:, of: deck, stamp: self.stamp, kind: "personal", direction: "shared")
    patch deck_format_path(of), params: { deck: { format: }, **across(kind:, direction:, stamp:, shown:) }
  end

  before { sign_in_as(member) }

  describe "the confirmation (AC-5.5)" do
    it "says how many borrowed copies go back, with the proxies sentence kept", :aggregate_failures do
      lend(2)
      lend(1, zone: "considering", location: nil)
      create(:deck_proxy, zone: deck.zone("main"), account: member.account, entry:, quantity: 2)

      get new_deck_removal_path(deck)

      expect(question).to eq("This removes the deck, and its zones and its 2 proxies are removed with it. " \
                             "No copy in your collection is removed or changed. 3 borrowed copies go back to the household collection.")
      expect(fields(removal_form)).to eq("kind" => "personal", "direction" => "shared", "household_stamp" => stamp, "borrowed_shown" => "3")
    end

    it "says one borrowed copy in the singular" do
      lend(1)

      get new_deck_removal_path(deck)

      expect(question).to end_with("No copy in your collection is removed or changed. 1 borrowed copy goes back to the household collection.")
    end

    it "says nothing of borrowed copies while the deck holds none", :aggregate_failures do
      shared

      get new_deck_removal_path(deck)

      expect(question).not_to include("borrowed")
      expect(fields(removal_form)["borrowed_shown"]).to eq("0")
    end
  end

  describe "removing (AC-5.5)" do
    it "puts the copies back where they came from, then removes the deck, with no loan left", :aggregate_failures do
      lend(2)

      remove(shown: 2)

      expect(response).to redirect_to(decks_path)
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq("Removed “Izzet Tempo”.")
      expect(Deck.where(id: deck.id)).to be_empty
      expect(Loan.where(account: shared)).to be_empty
      expect(shared.locations.loans).to be_empty
      expect(shared.lots.sole).to have_attributes(location_id: binder.id, quantity: 2)
    end

    it "refuses a deck that holds owned copies as before, its borrowed copies untouched", :aggregate_failures do
      lend(2)
      create_lot_in_zone(deck, "main", quantity: 1)
      before = held

      get new_deck_removal_path(deck)
      expect(html.at_css("h1").text).to eq("“Izzet Tempo” isn't empty")
      remove(shown: 2)

      expect(response).to have_http_status(:conflict)
      expect(held).to eq(before)
    end

    it "rolls the returns back when a lot reaches a zone after the check", :aggregate_failures do
      lend(2)
      borrowed = Loan.where(account: shared).pluck(:id)
      allow(Household::Crossing).to receive(:write).and_wrap_original do |original, **arguments, &block|
        create_lot_in_zone(deck, "main", quantity: 1)
        original.call(**arguments, &block)
      end

      remove(shown: 2)

      expect(response).to have_http_status(:conflict)
      expect(html.at_css("h1").text).to eq("“Izzet Tempo” isn't empty")
      expect(Loan.where(account: shared).pluck(:id)).to eq(borrowed)
      expect(deck.borrowed_copies).to eq(2)
      expect(shared.lots.where(location: binder)).to be_empty
    end

    it "answers 422 with the cap sentence when a household lot would pass 9,999, deck and loans unchanged", :aggregate_failures do
      lend(2)
      create(:lot, account: shared, entry:, location: binder, quantity: Lot::MAX_QUANTITY)
      before = held

      remove(shown: 2)

      expect(response).to have_http_status(:unprocessable_content)
      expect(html.at_css(".c-status__message--alert").text.squish).to eq("One lot can hold at most 9,999 copies.")
      expect(question).to end_with("2 borrowed copies go back to the household collection.")
      expect(fields(removal_form)["borrowed_shown"]).to eq("2")
      expect(held).to eq(before)
    end
  end

  describe "changing the format (AC-5.6)" do
    it "moves the copies to Considering, still borrowed, joined to the loan already there, and counts them", :aggregate_failures do
      lend(1, zone: "considering")
      lend(2, zone: "commander")
      there = Loan.find_by!(zone: deck.zone("considering"))

      reformat(shown: 3)

      expect(response).to redirect_to(decks_path)
      expect(flash[:notice]).to eq("Changed “Izzet Tempo” to Modern. 2 cards moved to Considering.")
      expect(Loan.where(account: shared).pluck(:id, :zone_id, :borrower_id)).to eq([ [ there.id, deck.zone("considering").id, member.id ] ])
      expect(shared.lots.sole).to have_attributes(location_id: there.location_id, quantity: 3)
      expect(deck.borrowed_copies).to eq(3)
    end

    it "re-points a loan with none to join, and leaves the loans of kept zones", :aggregate_failures do
      lend(1)
      lend(2, zone: "commander")
      kept = Loan.find_by!(zone: deck.zone("main"))
      moved = Loan.find_by!(zone: deck.zone("commander"))

      reformat(shown: 3)

      expect(kept.reload.zone).to eq(deck.zone("main"))
      expect(moved.reload.zone).to eq(deck.zone("considering"))
    end

    it "draws the page again at 422 with the borrowed copies the deck holds now", :aggregate_failures do
      lend(2)

      reformat("nope", shown: 0)

      expect(response).to have_http_status(:unprocessable_content)
      expect(fields(format_form)).to eq("kind" => "personal", "direction" => "shared", "household_stamp" => stamp, "borrowed_shown" => "2")
    end
  end

  describe "a page drawn before a borrow, sent after it (AC-8.7)" do
    before { shared }

    it "removes nothing and reads the reload line", :aggregate_failures do
      get new_deck_removal_path(deck)
      drawn = fields(removal_form)
      expect(drawn["borrowed_shown"]).to eq("0")
      lend(2)
      before = held

      delete deck_path(deck), params: drawn

      expect(response).to redirect_to(decks_path)
      expect(response).to have_http_status(:see_other)
      expect(flash[:alert]).to eq(reload_line)
      expect(held).to eq(before)
    end

    it "changes no format and reads the reload line", :aggregate_failures do
      get edit_deck_format_path(deck)
      drawn = fields(format_form)
      expect(drawn["borrowed_shown"]).to eq("0")
      lend(2)
      before = held

      patch deck_format_path(deck), params: { deck: { format: "mtg/modern" }, **drawn }

      expect(response).to redirect_to(decks_path)
      expect(flash[:alert]).to eq(reload_line)
      expect(held).to eq(before)
    end

    it "changes nothing when the page was drawn with no household showing, and so with no stamp", :aggregate_failures do
      lend(2, zone: "commander")
      before = held

      remove(shown: 0, stamp: nil, direction: nil)
      expect(flash[:alert]).to eq(reload_line)
      reformat(shown: 0, stamp: nil, direction: nil)

      expect(flash[:alert]).to eq(reload_line)
      expect(held).to eq(before)
    end
  end

  it "lands a stale stamp with the reload line and changes nothing (AC-8.6)", :aggregate_failures do
    lend(2, zone: "commander")
    before = held

    remove(shown: 2, stamp: "0" * 64)
    expect(response).to redirect_to(decks_path)
    expect(flash[:alert]).to eq(reload_line)
    reformat(shown: 2, stamp: "0" * 64)

    expect(response).to redirect_to(decks_path)
    expect(flash[:alert]).to eq(reload_line)
    expect(held).to eq(before)
  end

  describe "a failure part way (AC-8.5)" do
    def fail_on_delete_of(kind)
      ActiveRecord::Base.connection.execute(
        "CREATE TRIGGER fail_delete BEFORE DELETE ON locations WHEN OLD.kind = '#{kind}' BEGIN SELECT RAISE(ABORT, 'forced'); END")
    end

    it "changes neither collection when the removal fails after the returns", :aggregate_failures do
      lend(2)
      fail_on_delete_of("deck")
      before = held

      expect { remove(shown: 2) }.to raise_error(ActiveRecord::StatementInvalid, /forced/)
      expect(held).to eq(before)
    end

    it "changes neither collection when a format change fails after the loans moved", :aggregate_failures do
      lend(2, zone: "commander")
      fail_on_delete_of("deck_zone")
      before = held

      expect { reformat(shown: 2) }.to raise_error(ActiveRecord::StatementInvalid, /forced/)
      expect(held).to eq(before)
    end
  end

  describe "with no household to write across" do
    it "carries neither direction nor stamp while households don't show, and removes and changes as before", :aggregate_failures do
      alone = create(:user)
      reset!
      sign_in_as(alone)
      mine = create(:deck, account: alone.account, format: "commander")

      get edit_deck_format_path(mine)
      expect(fields(format_form(mine))).to eq("borrowed_shown" => "0").or eq("kind" => "personal", "borrowed_shown" => "0")
      patch deck_format_path(mine), params: { deck: { format: "mtg/modern" }, **fields(format_form(mine)) }
      expect(mine.reload.format).to eq("modern")

      get new_deck_removal_path(mine)
      expect(fields(removal_form(mine)).keys - [ "kind" ]).to eq([ "borrowed_shown" ])
      delete deck_path(mine), params: fields(removal_form(mine))

      expect(Deck.where(id: mine.id)).to be_empty
    end

    it "carries neither in the household collection, whose deck is removed and changed as before", :aggregate_failures do
      use_household_collection(member)
      theirs = create(:deck, account: shared, format: "commander")

      get edit_deck_format_path(theirs)
      drawn = fields(format_form(theirs))
      expect(drawn).to eq("kind" => "shared", "borrowed_shown" => "0")
      patch deck_format_path(theirs), params: { deck: { format: "mtg/modern" }, **drawn }
      expect(theirs.reload.format).to eq("modern")

      get new_deck_removal_path(theirs)
      expect(fields(removal_form(theirs))).to eq("kind" => "shared", "borrowed_shown" => "0")
      delete deck_path(theirs), params: fields(removal_form(theirs))

      expect(Deck.where(id: theirs.id)).to be_empty
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers

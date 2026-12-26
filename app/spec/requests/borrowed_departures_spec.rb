require "rails_helper"

# Spec 142 Story 6, AC-4.6: what happens to a loan when the borrower leaves, is removed, is deleted or is renamed, and what
# the confirmations and the counts say of borrowed copies.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, its two members, the deck and the card every example starts from
RSpec.describe "Borrowed copies when people change", type: :request do
  let!(:members) { household_of_two }
  let(:owner) { members.first }
  let(:member) { members.last }
  let(:shared) { household_collection_of(owner) }
  let(:deck) { create(:deck, account: member.account, name: "Izzet Tempo") }
  let(:entry) { create(:mtg_printing, entry: create(:catalog_entry, name: "Sol Ring")).entry }

  def html = Nokogiri::HTML5(response.body)
  def question = html.at_css(".c-confirm p").text.squish
  def lend(quantity, to: member, into: deck) = lend_to_zone(to, into, "main", entry:, quantity:)
  def loan = shared.loans.sole

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  # The household's table as +user+ sees it.
  def household_table(user)
    switch_to(user)
    use_household_collection(user)
    get collection_path(view: "table")
    html.css("table.c-table--collection tbody tr").map { it.text.squish }.join(" | ")
  end

  def mark_returned
    lot = shared.lots.borrowed.sole
    post lot_marked_return_path(lot), params: { return: { copies: lot.quantity.to_s }, **drawn_for_household }
  end

  # The copies stay the household's, marked with +name+, not free, and tied to no one.
  def expect_still_borrowed_by(name)
    expect(loan).to have_attributes(borrower_id: nil, zone_id: nil)
    expect(loan.location.label).to eq("Borrowed by #{name}")
    expect(shared.lots.sole).to have_attributes(location_id: loan.location_id, quantity: 3)
    expect(shared.lots.free).to be_empty
    expect(deck.borrowed_copies).to eq(0)
  end

  describe "the confirmations (AC-6.1)" do
    it "tells a leaver how many copies they have borrowed, which stay marked as theirs", :aggregate_failures do
      lend(3)
      sign_in_as(member)

      get new_household_membership_removal_path

      expect(question).to end_with("which stays with the household. You've borrowed 3 copies from the household collection. " \
                                   "They stay marked as borrowed by you until someone marks them returned.")
    end

    it "tells a manager how many copies the member they remove has borrowed", :aggregate_failures do
      lend(3)
      sign_in_as(owner)

      get new_household_member_removal_path(member.id)

      expect(question).to include("Sam joined ")
      expect(question).to end_with("Sam has borrowed 3 copies. They stay marked as borrowed until someone marks them returned.")
    end

    it "says one copy in the singular", :aggregate_failures do
      lend(1)
      sign_in_as(member)
      get new_household_membership_removal_path
      expect(question).to end_with("You've borrowed 1 copy from the household collection. " \
                                   "It stays marked as borrowed by you until someone marks it returned.")

      switch_to(owner)
      get new_household_member_removal_path(member.id)
      expect(question).to end_with("Sam has borrowed 1 copy. It stays marked as borrowed until someone marks it returned.")
    end

    it "adds nothing for a member who has borrowed none, whatever another has", :aggregate_failures do
      lend(2, to: owner, into: create(:deck, account: owner.account))
      sign_in_as(member)
      get new_household_membership_removal_path
      expect(question).not_to include("borrowed")

      switch_to(owner)
      get new_household_member_removal_path(member.id)
      expect(question).not_to include("borrowed")
    end
  end

  describe "a departure (AC-6.2)" do
    before { lend(3) }

    def expect_cut_for_the_household_and_the_deck
      expect_still_borrowed_by("Sam")
      expect(household_table(owner)).to include("Borrowed by Sam")

      switch_to(member)
      get deck_path(deck)
      expect(response).to have_http_status(:ok)
      expect(html.at_css("main").text).not_to include("Sol Ring")
      expect(html.at_css("main").text).not_to include("Borrowed")
    end

    it "keeps the copies borrowed, unlinked, when the borrower leaves", :aggregate_failures do
      sign_in_as(member)

      delete household_membership_path

      expect_cut_for_the_household_and_the_deck
    end

    it "keeps the copies borrowed, unlinked, when a manager removes the borrower", :aggregate_failures do
      sign_in_as(owner)

      delete household_member_path(member.id)

      expect_cut_for_the_household_and_the_deck
    end

    it "leaves the loans unlinked when the person joins again, and any member marks them returned (AC-6.5)", :aggregate_failures do
      expect(Household::Leaving.new(user: member).leave!).to eq(:left)

      join_household(member, of: owner)

      expect_still_borrowed_by("Sam")
      sign_in_as(member)
      use_household_collection(member)
      mark_returned
      expect(shared.loans).to be_empty
      expect(shared.lots.sole).to have_attributes(location_id: nil, quantity: 3)
    end
  end

  describe "an admin" do
    let(:admin) { create(:admin, name: "Ann") }

    before { lend(3) }

    def update(user, name: user.name, email_address: user.email_address, password: "")
      patch admin_user_path(user), params: { user: { name:, email_address:, password: } }
    end

    it "leaves \"Borrowed by <the name they had>\" after deleting the borrower, until it is marked returned (AC-6.3)", :aggregate_failures do
      sign_in_as(admin)

      delete admin_user_path(member)

      expect(User.where(id: member.id)).to be_empty
      expect(loan).to have_attributes(borrower_id: nil, zone_id: nil)
      expect(household_table(owner)).to include("Borrowed by Sam")
      mark_returned
      expect(shared.loans).to be_empty
    end

    it "renames the linked loans with the user and not the unlinked ones, and is shown nothing of them (AC-6.4)", :aggregate_failures do
      unlinked = create(:loan, :unlinked, account: shared, location: shared.locations.create!(kind: "loan", loan_name: "Sam"))
      create(:lot, account: shared, entry:, location: unlinked.location)
      linked = shared.loans.where.not(borrower_id: nil).sole
      sign_in_as(admin)

      update(member, name: "Samuel")

      expect(linked.location.reload.name).to eq("Samuel")
      expect(linked.location.name_key).to start_with("borrowed by samuel\u0001")
      expect(unlinked.location.reload.name).to eq("Sam")
      follow_redirect!
      expect(html.at_css(".c-status").text.squish).to eq("Saved.")
      expect(response.body).not_to include("Borrowed")
    end

    it "writes no loan when the name stays, or the change is refused", :aggregate_failures do
      sign_in_as(admin)
      before = loan.location.attributes

      update(member, email_address: "sam.b@example.test", password: "a brand new password")
      update(member, name: "Samuel", email_address: "")

      expect(response).to have_http_status(:unprocessable_content)
      expect(loan.location.reload.attributes).to eq(before)
    end

    it "keeps the old name when the loans can't be renamed", :aggregate_failures do
      sign_in_as(admin)
      ActiveRecord::Base.connection.execute("CREATE TRIGGER fail_rename BEFORE UPDATE ON locations BEGIN SELECT RAISE(ABORT, 'forced'); END")

      expect { update(member, name: "Samuel") }.to raise_error(ActiveRecord::StatementInvalid, /forced/)

      expect(member.reload.name).to eq("Sam")
    end

    it "counts the borrowed copies as the household's on the users page and names none (AC-4.6)", :aggregate_failures do
      sign_in_as(admin)

      get admin_users_path

      row = html.at_css(".c-admin__households tbody tr")
      expect(row.css("td").last.text.strip).to eq("3")
      expect(response.body).not_to include("Sol Ring")
      expect(response.body).not_to include("Borrowed")
    end
  end

  it "counts borrowed copies on \"The household collection isn't empty\" and names none (AC-4.6)", :aggregate_failures do
    lend(3, to: owner, into: create(:deck, account: owner.account))
    expect(Household::Leaving.new(user: member).leave!).to eq(:left)
    other = create(:user, name: "Noor")
    sign_in_as(owner)

    post household_membership_path, params: { invitation_code: invitation_code_for(other) }
    follow_redirect! if response.redirect?

    expect(html.at_css("h1").text).to eq("The household collection isn't empty")
    expect(question).to start_with("It still holds 3 copies.")
    expect(response.body).not_to include("Sol Ring")
    expect(response.body).not_to include("Borrowed")
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers

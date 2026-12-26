require "rails_helper"

# Spec 123 Story 9 (decision 15; spec 122 O1, O2 and O4 to O6) and the departure half of AC-3.7: a departure ends the
# departed person's reach, takes their working state out of the household collection and keeps what the household shares.
# O3, the household collection a departure can't leave without a member, is in spec/requests/household_joining_spec.rb and
# spec/requests/admin/users_spec.rb (AC-9.3).
#
# Each browser is a session of its own, switched by the switch itself, and every departure is made through the app.
RSpec.describe "A member who departs", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let!(:sam) { join_household(create(:user, name: "Sam"), of: ada) }

  def shared = @shared ||= household_collection_of(ada)
  def sentence = "You're now in your collection."
  def removal = "You're no longer in Ada's household."

  # A browser signed in as +user+, switched to the household collection when +household+.
  def browser(user, household: false)
    open_session.tap do |tab|
      tab.post session_path, params: { email_address: user.email_address, password: AuthenticationHelpers::PASSWORD }
      tab.post working_collection_path, params: { kind: "shared", return_to: collection_path } if household
    end
  end

  def remove_sam = browser(ada).delete(household_member_path(sam.id))
  def page_of(tab) = Nokogiri::HTML5(tab.response.body)
  def status_of(tab) = page_of(tab).css("#status .c-status__message").map { it.text.squish }
  def prefetch_meta(tab) = page_of(tab).at("meta[name='turbo-prefetch']")

  # The status lines of the next page the browser is shown.
  def next_page(tab, path = collection_path)
    tab.get path
    expect(tab.response).to have_http_status(:ok)
    status_of(tab)
  end

  describe "the sessions of a removed member (AC-9.1)" do
    let!(:own) { browser(sam) }
    let!(:household) { browser(sam, household: true) }

    before do
      owned_printing("Own Goblin", account: sam.account)
      owned_printing("House Dragon", account: shared)
      remove_sam
    end

    # Both show Sam's own collection, and a household record is not found from either.
    def expect_only_their_own_collection
      house_lot = shared.lots.sole
      [ own, household ].each do |tab|
        tab.get collection_path
        expect(tab.response.body).to include("Own Goblin")
        expect(tab.response.body).not_to include("House Dragon")
        tab.get edit_lot_path(house_lot)
        expect(tab.response).to have_http_status(:not_found)
      end
    end

    it "says it once on the session that was in the household collection, and the removal's alert on whichever asks first", :aggregate_failures do
      expect(next_page(own)).to eq([ removal ])
      expect(next_page(household)).to eq([ sentence ])
      expect(page_of(household).at("#status p.c-status__message--alert[data-turbo-temporary]").text).to eq(sentence)
      # Nothing but the line, so that the page Turbo keeps has no empty strip.
      expect(page_of(household).at("#status").children.map(&:name)).to eq([ "p" ])

      expect([ next_page(household), next_page(own) ]).to eq([ [], [] ])
      expect_only_their_own_collection
    end

    it "says both on the household session's page when that one asks first, the removal's first", :aggregate_failures do
      expect(next_page(household)).to eq([ removal, sentence ])
      expect(next_page(own)).to eq([])
      expect(next_page(household)).to eq([])
      expect_only_their_own_collection
    end

    it "keeps the sentence for a page the person is shown", :aggregate_failures do
      next_page(own) # the removal's alert is used up, so only the sentence is owed
      unshown = {
        "a HEAD" => -> { household.head collection_path },
        "a Turbo frame's request" => -> { household.get collection_path, headers: { "Turbo-Frame" => "results" } },
        "the scanner" => -> { household.get scanner_path },
        "a redirecting GET" => -> { household.get new_household_membership_removal_path },
        "a form's answer" => -> { household.post locations_path, params: { location: { name: "" }, **drawn_for_own } }
      }

      unshown.each do |name, request|
        request.call
        expect(household.response.body).not_to include("now in your collection"), "#{name} says it"
        expect(Session.where(user: sam, shared_collection: true).count).to eq(1), "#{name} used it up"
      end
      expect(next_page(household)).to eq([ sentence ])
    end

    it "neither shows nor uses it on a prefetch, and turns prefetch off", :aggregate_failures do
      next_page(own)

      household.get collection_path, headers: { "X-Sec-Purpose" => "prefetch" }

      expect(status_of(household)).to eq([])
      expect(prefetch_meta(household)&.[]("content")).to eq("false")
      expect(next_page(household)).to eq([ sentence ])
      expect(prefetch_meta(household)).to be_nil
    end

    # A page drawn before the removal still has the switch.
    it "keeps the sentence through a press of \"My collection\" on a page drawn before", :aggregate_failures do
      next_page(own)

      household.post working_collection_path, params: { kind: "personal", return_to: collection_path }
      household.follow_redirect!

      expect(status_of(household)).to eq([ sentence ])
    end

    it "is claimed by one request", :aggregate_failures do
      first, second = Array.new(2) { Session.find_by!(user: sam, shared_collection: true) }
      account = sam.reload.account

      expect([ first.claim_departure_notice(account), second.claim_departure_notice(account) ]).to eq([ true, false ])
      expect([ first.changed?, first.shared_collection ]).to eq([ false, false ])
    end

    it "drops the sentence on a join before the next page", :aggregate_failures do
      olga = create(:user, name: "Olga")

      household.post household_membership_path, params: { invitation_code: invitation_code_for(olga), **drawn_for_own }
      household.follow_redirect!

      expect(status_of(household)).to eq([ removal, "You joined Olga's household." ])
      expect(next_page(household)).to eq([])
    end

    it "drops the sentence on a new household collection before the next page", :aggregate_failures do
      join_household(create(:user, name: "Noor"), of: sam)

      expect(next_page(household)).to eq([ removal ])
      expect(next_page(household)).to eq([])
    end
  end

  describe "a member who leaves (AC-9.1)" do
    let!(:leaving) { browser(sam, household: true) }
    let!(:other) { browser(sam, household: true) }
    let!(:own) { browser(sam) }

    it "is told on the leaver's line, and once on each other session that was in the household collection", :aggregate_failures do
      leaving.delete household_membership_path
      leaving.follow_redirect!

      expect(status_of(leaving)).to eq([ "You left Ada's household. #{sentence}" ])
      expect(next_page(leaving)).to eq([])
      expect(next_page(other)).to eq([ sentence ])
      expect(next_page(other)).to eq([])
      expect(next_page(own)).to eq([])
    end

    it "is not told it when they leave from a session in their own collection" do
      own.delete household_membership_path
      own.follow_redirect!

      expect(status_of(own)).to eq([ "You left Ada's household." ])
    end
  end

  # Spec 123 decision 9: a departed member's list, sitting and upload in the household collection go, the file with them.
  describe "working state in the household collection (AC-3.7)" do
    let(:card) { create(:mtg_printing, finishes: %w[nonfoil]).entry }

    def fill(account, member)
      NumberEntry.add!(account:, user: member, entry: card, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16))
      Scanner::Sitting.add!(account:, user: member, printing: card, finish: "nonfoil", reading_key: SecureRandom.hex(16))
      ImportUpload.store!(account:, user: member, bytes: "{}", plan: ImportHelpers::FakePlan.new("fp"))
    end

    # The member's list, its lines, their sitting, its entries and their upload in one collection, counted.
    def working_rows(account, member)
      lists = NumberEntry.where(account:, user_id: member.id)
      sittings = Scanner::Sitting.where(account:, user_id: member.id)
      [ lists, NumberEntry::Line.where(number_entry_id: lists), sittings, Scanner::SittingEntry.where(scanner_sitting_id: sittings),
        ImportUpload.where(account:, user_id: member.id) ].map(&:count)
    end

    def kept?(blob) = [ ActiveStorage::Blob.exists?(blob.id), blob.service.exist?(blob.key) ]
    def blob_of(account, member) = account.import_upload(member).file.blob

    before do
      [ ada, sam ].each { fill(shared, it) }
      fill(sam.account, sam)
    end

    { "leaves" => -> { browser(sam).delete(household_membership_path) }, "is removed" => -> { remove_sam } }.each do |departure, how|
      it "goes when the member #{departure}, and the rest stays", :aggregate_failures do
        gone = blob_of(shared, sam)
        kept = [ blob_of(shared, ada), blob_of(sam.account, sam) ]
        copies = shared.lots.sum(:quantity)

        response = instance_exec(&how)

        expect(response).to eq(303)
        expect(Membership.find_by!(user_id: sam.id).household).not_to eq(shared.household)
        expect(working_rows(shared, sam)).to eq([ 0, 0, 0, 0, 0 ])
        expect(kept?(gone)).to eq([ false, false ])
        expect([ working_rows(shared, ada), working_rows(sam.account, sam) ]).to eq([ [ 1, 1, 1, 1, 1 ] ] * 2)
        expect(kept.map { kept?(it) }).to eq([ [ true, true ] ] * 2)
        expect(shared.lots.sum(:quantity)).to eq(copies) # the cards they added are the household's
      end
    end

    it "stays, with its file, when the departure fails", :aggregate_failures do
      blob = blob_of(shared, sam)
      sam.account.update_column(:currency, "XXX") # the account can't be saved, after the working state is discarded

      expect { Household::Leaving.new(user: sam).leave! }.to raise_error(ActiveRecord::RecordInvalid)

      expect(working_rows(shared, sam)).to eq([ 1, 1, 1, 1, 1 ])
      expect(kept?(blob)).to eq([ true, true ])
    end
  end

  # A departure ends what the person could do in the household collection for good, so coming back starts clean.
  describe "a member who departs and joins again" do
    let!(:tab) { browser(sam, household: true) }

    def rejoin
      join_household(sam, of: ada)
      tab.post working_collection_path, params: { kind: "shared", return_to: collection_path }
    end

    # A Got it and a bulk removal of household copies, and the addresses of their two Undos.
    def make_something_to_undo
      house = owned_printing("House Dragon", account: shared, quantity: 2)
      wish = create(:wish, account: shared, entry: house.entry, finish: "foil", quantity: 2)
      tab.post wish_acquisition_path(wish),
        params: { lot: { quantity: "1", condition: "", price_paid: "" }, shown: Wish::GotIt.shown_for(wish), **drawn_for_household }
      tab.post collection_selection_path, params: { q: "", **drawn_for_household }
      tab.patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0",
        shown_ids: [ house.id ], ticked_ids: [ house.id ], **drawn_for_household }
      tab.post collection_bulk_removals_path, params: drawn_for_household
      [ collection_bulk_removal_undo_path(BulkRemoval.sole), wish_acquisition_undo_path(Wish::Acquisition.sole) ]
    end

    it "can't send the Undos of before, and has no selection left", :aggregate_failures do
      undos = make_something_to_undo
      remove_sam
      rejoin
      before = shared.lots.order(:id).map(&:attributes)

      undos.each { tab.post it, params: drawn_for_household }

      expect(shared.lots.order(:id).map(&:attributes)).to eq(before)
      expect(BulkRemoval.where(account: shared).undoable).to be_empty
      expect(Wish::Acquisition.where(account: shared).usable).to be_empty
      expect(BulkSelection.where(account: shared)).to be_empty
    end

    it "does not get back a list written while the removal was committing", :aggregate_failures do
      card = create(:mtg_printing, finishes: %w[nonfoil]).entry
      remove_sam
      NumberEntry.add!(account: shared, user: sam, entry: card, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16))

      rejoin

      expect(shared.number_entry(sam)).to be_nil
    end
  end

  # Spec 122 O2: what a session holds of the household collection is found only through both.
  describe "a removed member's selection and Undos of household copies (AC-9.2)" do
    let!(:tab) { browser(sam, household: true) }

    def for_the_household = "Nothing was changed. This page was for the household collection, and you're now in your collection."
    def undos = [ collection_bulk_removal_undo_path(BulkRemoval.sole), wish_acquisition_undo_path(Wish::Acquisition.sole) ]

    def select(lot)
      tab.post collection_selection_path, params: { q: "", **drawn_for_household }
      tab.patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0",
        shown_ids: [ lot.id ], ticked_ids: [ lot.id ], **drawn_for_household }
    end

    def held
      [ Lot, Wish, Wish::Acquisition, BulkRemoval, BulkSelection, BulkSelection::Mark ].map { |model| model.order(:id).map(&:attributes) }
    end

    # A Got it, a bulk removal and then a selection, all of household copies, and the removal from the household.
    before do
      house = owned_printing("House Dragon", account: shared, quantity: 2)
      wish = create(:wish, account: shared, entry: house.entry, finish: "foil", quantity: 2)
      tab.post wish_acquisition_path(wish),
        params: { lot: { quantity: "1", condition: "", price_paid: "" }, shown: Wish::GotIt.shown_for(wish), **drawn_for_household }
      select(house)
      tab.post collection_bulk_removals_path, params: drawn_for_household
      select(owned_printing("House Wurm", account: shared))
      remove_sam
    end

    it "answers 404 to each Undo, sent for their own collection or with no kind, and restores nothing", :aggregate_failures do
      before = held
      expect(BulkRemoval.sole.account).to eq(shared) # there to be asked for, though the departure ended it
      expect(BulkSelection.where(account: shared)).to be_empty

      undos.product([ drawn_for_own, {} ]).each do |path, kind|
        tab.post path, params: kind
        expect(tab.response).to have_http_status(:not_found), "#{path} #{kind} answered #{tab.response.status}"
      end

      expect(held).to eq(before)
    end

    it "writes nothing for an Undo button drawn before the removal, and says why", :aggregate_failures do
      before = held

      undos.each do |path|
        tab.post path, params: drawn_for_household
        expect([ tab.response.status, tab.flash[:alert] ]).to eq([ 303, for_the_household ]), path
      end

      expect(held).to eq(before)
    end

    # Households show for them no more, so the bulk move's page and send are not there at all (spec 140 AC-5.7).
    it "finds no move of a selection to the other collection, and writes nothing", :aggregate_failures do
      before = held

      tab.get new_collection_crossing_path
      expect(tab.response).to have_http_status(:not_found)
      tab.post collection_crossing_path, params: { direction: "shared", household_stamp: "0" * 64, counted: "0" * 64,
        move: { location_id: "" }, **drawn_for_own }
      expect(tab.response).to have_http_status(:not_found)

      expect(held).to eq(before)
    end

    it "shows the selection on no bulk page", :aggregate_failures do
      tab.get collection_path(view: "table", bulk: 1)

      expect(tab.response.body).not_to include("House Wurm", "House Dragon")
      expect(page_of(tab).css("input[name='ticked_ids[]'][checked]")).to be_empty

      [ new_collection_condition_change_path, new_collection_move_path, new_collection_bulk_removal_path ].each do |path|
        tab.get path
        tab.follow_redirect!
        expect(status_of(tab)).to include("Select at least one item."), path
      end
    end
  end

  # Spec 122 O4: a household of one whose household collection holds something still shows it, so it can be emptied.
  it "leaves the household collection showing to the one who stays while it holds something (AC-9.4)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- before the removal of the copy and after it
    tab = browser(ada)
    lot = create(:lot, account: shared)
    switch = -> { page_of(tab).at(".c-scope") }
    heading = -> { page_of(tab).at("main h1").text }

    tab.delete household_member_path(sam.id)

    tab.get collection_path
    expect(switch.call).to be_present
    tab.get household_path
    expect(heading.call).to eq("Ada's household")
    expect(page_of(tab).at("main .c-pagehead__stats").text).to eq("1 member · 1 copy in the household collection")
    expect(page_of(tab).css("main h2").map(&:text)).to eq([ "Members", "Invitation code", "Join a household" ])

    tab.post working_collection_path, params: { kind: "shared", return_to: collection_path }
    tab.delete lot_path(lot), params: drawn_for_household
    tab.post working_collection_path, params: { kind: "personal", return_to: collection_path }

    tab.get collection_path
    expect(switch.call).to be_nil
    tab.get household_path
    expect(heading.call).to eq("Household")
  end

  # Spec 122 O5: the confirmations count the household collection and the reader's own, never another member's.
  it "names the household collection on the two confirmations (AC-9.5)", :aggregate_failures do
    create(:lot, account: shared, quantity: 312)
    create(:lot, account: ada.account, quantity: 37)
    create(:lot, account: sam.account, quantity: 1204)
    joined = Membership.find_by!(user_id: sam.id).created_at.utc.strftime("%-d %B %Y")
    sentences = ->(tab) { page_of(tab).css("main .c-confirm p").map { it.text.squish } }

    leaver = browser(sam)
    leaver.get new_household_membership_removal_path
    expect(sentences.call(leaver)).to eq([ "You keep your own collection, 1,204 copies. " \
      "You will no longer see or change the household collection, 312 copies, which stays with the household." ])
    expect(page_of(leaver).at("main").text).not_to include("37")

    manager = browser(ada)
    manager.get new_household_member_removal_path(sam.id)
    expect(sentences.call(manager)).to eq([ "Sam keeps their own collection. " \
      "Sam will no longer see or change the household collection, and nothing in it changes. Sam joined #{joined}." ])
    expect(page_of(manager).at("main").text).not_to include("1,204", "312")
  end

  # Spec 122 O6: the household a departure makes is made as a new sign-up's is.
  it "gives the household a departure makes what a new sign-up's has, no household collection (AC-9.6)", :aggregate_failures do
    noor = join_household(create(:user, name: "Noor"), of: ada)
    fresh = create(:user, name: "Olga")

    browser(sam).delete household_membership_path
    browser(ada).delete household_member_path(noor.id)

    [ sam, noor, fresh ].each do |user|
      household = Membership.find_by!(user_id: user.id).household
      expect([ household.name, household.shared_account ]).to eq([ "#{user.name}'s household", nil ])
    end
    expect_household_invariants!
  end
end

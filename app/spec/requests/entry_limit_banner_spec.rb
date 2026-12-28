require "rails_helper"

# Spec 174 Story 1 and AC-5.2, AC-5.4, AC-6.1: a household past its plan's limit is told so on every page of a collection,
# from its stored count, and nowhere else.
RSpec.describe "The banner of a household past its plan's limit", type: :request do
  let(:user) { create(:user, name: "Ada") }
  let(:account) { user.account }
  let(:remedy) { "Remove some, or ask whoever runs this site for a larger plan." }

  def html = Nokogiri::HTML5(response.body)

  def banner = html.at_css("#entry_limit")&.text&.squish

  def below(count, subject = "You have")
    "#{subject} #{count} different printings. The Free plan includes 500 and takes no new one past 550. #{remedy}"
  end

  def past(count, subject = "You have")
    "#{subject} #{count} different printings. The Free plan includes 500, so no new printing can be added. " \
      "Everything already here can still be viewed, edited, moved and exported. #{remedy}"
  end

  def household_of(someone) = Membership.find_by!(user_id: someone.id).household

  # The count a page reads, as the writes before it would have left it.
  def store(count, of: user) = Household.where(id: household_of(of).id).update_all(entry_count: count)

  def banner_of(path)
    get path
    expect(response).to have_http_status(:ok), "#{path} answered #{response.status}"
    banner
  end

  # Each page of a collection that AC-1.1 names.
  def collection_pages(entry)
    [ collection_path, catalog_entries_path, catalog_entry_path(entry), decks_path, locations_path, wishes_path,
      collection_number_entry_path, new_collection_import_preview_path, more_path ]
  end

  def switch_to(someone)
    delete session_path # signing in while signed in only redirects
    sign_in_as(someone)
  end

  context "when hosted", :hosted do
    before { sign_in_as(user) }

    it "shows the first sentence at 501 and 549 and the second from 550 on every page of a collection", :aggregate_failures do # AC-1.1, AC-1.2
      entry = create(:mtg_printing).entry
      { 501 => below("501"), 549 => below("549"), 550 => past("550"), 600 => past("600") }.each do |count, sentence|
        store(count)
        collection_pages(entry).each { expect(banner_of(it)).to eq(sentence), "#{it} at #{count}" }
      end
    end

    it "draws it once, under the header and outside the live region", :aggregate_failures do
      store(501)

      get collection_path

      notice = html.at_css("#entry_limit")
      expect(html.css("#entry_limit").size).to eq(1)
      expect(notice["class"]).to eq("c-status__message c-status__message--alert")
      expect(notice.parent.to_h).to eq("class" => "c-status")
      expect(notice.parent.next_element["id"]).to eq("status")
      expect(notice.parent.previous_element.name).to eq("header")
    end

    it "counts what the household holds when nothing is stored", :aggregate_failures do
      fill_printings(account, 501)

      expect(banner_of(collection_path)).to eq(below("501"))
      expect(household_of(user).entry_count).to eq(501)
    end

    it "says the household has, in both collections, when households show", :aggregate_failures do # AC-1.3
      join_household(create(:user, name: "Sam"), of: user)
      store(1204)

      expect(banner_of(collection_path)).to eq(past("1,204", "The household has"))
      expect(html.at_css("#entry_limit").parent.previous_element["class"]).to include("c-scope")

      use_household_collection(user)
      expect(banner_of(collection_path)).to eq(past("1,204", "The household has"))
    end

    it "shows none at 500, or for a plan without a printing limit at 600", :aggregate_failures do # AC-1.4
      store(500)
      expect(banner_of(collection_path)).to be_nil

      store(600)
      household_of(user).update!(plan_key: "family")
      expect(banner_of(collection_path)).to be_nil

      household_of(user).update_column(:plan_key, "gold")
      expect(banner_of(collection_path)).to be_nil
    end

    it "shows none on an admin page, the household page, the licences page or a scanner page", :aggregate_failures do # AC-1.5
      admin = create(:admin, name: "Ann")
      store(600, of: admin)
      switch_to(admin)

      expect(banner_of(collection_path)).to eq(past("600"))
      [ admin_users_path, household_path, licences_path, scanner_path ].each { expect(banner_of(it)).to be_nil, it }
    end

    it "goes once removals bring the count to 500", :aggregate_failures do # AC-1.6
      fill_printings(account, 501)
      expect(banner_of(collection_path)).to eq(below("501"))

      delete lot_path(account.lots.first)

      expect(response).to have_http_status(:see_other)
      expect(banner_of(collection_path)).to be_nil
    end

    describe "a household's count on its next page" do # AC-5.2
      let(:sam) { create(:user, name: "Sam") }

      before do
        fill_printings(account, 10)
        fill_printings(sam.account, 501)
        store(10)
        store(501, of: sam)
      end

      def page_of(someone)
        switch_to(someone)
        banner_of(collection_path)
      end

      def joined = join_household(sam, of: user)

      it "follows a join", :aggregate_failures do
        expect(page_of(sam)).to eq(below("501"))

        joined

        expect(page_of(user)).to eq(below("511", "The household has"))
        expect(page_of(sam)).to eq(below("511", "The household has"))
      end

      it "follows a leave", :aggregate_failures do
        joined
        expect(page_of(user)).to eq(below("511", "The household has"))

        Household::Leaving.new(user: sam).leave!

        expect(page_of(user)).to be_nil
        expect(page_of(sam)).to eq(below("501"))
      end

      it "follows a removal", :aggregate_failures do
        joined
        expect(page_of(sam)).to eq(below("511", "The household has"))

        Household::Leaving.new(user:).remove!(sam.id)

        expect(page_of(user)).to be_nil
        expect(page_of(sam)).to eq(below("501"))
      end

      it "follows a deleted user", :aggregate_failures do
        joined
        expect(page_of(user)).to eq(below("511", "The household has"))

        sam.destroy!

        expect(page_of(user)).to be_nil
      end

      it "follows a plan set and then a write", :aggregate_failures do
        expect(page_of(sam)).to eq(below("501"))
        household_of(sam).update!(plan_key: "family")
        post locations_path, params: { location: { name: "Box" } }
        expect([ banner_of(collection_path), household_of(sam).entry_count ]).to eq([ nil, nil ])

        household_of(sam).update!(plan_key: "free")
        post locations_path, params: { location: { name: "Binder" } }
        expect(banner_of(collection_path)).to eq(below("501"))
      end
    end

    describe "what the banner reads" do # AC-5.4
      # The statements of the More page, which reads nothing of a lot itself, that name the lots table.
      def lot_statements
        recorder = StatementRecorder.new
        ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { get more_path }
        recorder.statements.map(&:sql).grep(/\blots\b/)
      end

      def counts(statements) = statements.grep(/COUNT\(DISTINCT/)

      it "reads no lot when the count is stored", :aggregate_failures do
        store(600)

        with_banner = lot_statements
        expect(banner).to eq(past("600"))

        # What is left is the question whether households show, asked with hosted mode off too (spec 123).
        allow(Hosted).to receive(:on?).and_return(false)
        expect(with_banner).to eq(lot_statements)
        expect(counts(with_banner)).to be_empty
      end

      it "reads the lots only to count what was not stored" do
        fill_printings(account, 501)

        expect(counts(lot_statements).size).to eq(1)
      end
    end
  end

  context "when a visitor reads the open catalog", :hosted, :public_catalog do
    it "shows none", :aggregate_failures do # AC-1.4
      store(600)

      expect(banner_of(catalog_entries_path)).to be_nil
      expect(banner_of(catalog_entry_path(create(:mtg_printing).entry))).to be_nil
    end
  end

  context "with hosted mode off", hosted: false do
    before { sign_in_as(user) }

    it "shows none on any page of a collection", :aggregate_failures do # AC-6.1
      entry = create(:mtg_printing).entry
      Household.where(id: account.household_id).update_all(plan_key: "free")
      store(600)

      collection_pages(entry).each { expect(banner_of(it)).to be_nil, it }
    end
  end
end

require "rails_helper"

# Spec 131: the admin users page names each user's household and counts what each household collection holds, and shows
# nothing else of one; deleting a household's only member says that the household goes with them.
RSpec.describe "Households on the admin users page", type: :request do
  let!(:admin) { create(:admin, name: "Ann") }

  before { sign_in_as(admin) }

  def main = Nokogiri::HTML5(response.body).at_css("main")
  def users_table = main.at_css("table")
  def user_row(user) = users_table.css("tbody tr").find { it.at_css(".c-table__sub").text.include?(user.email_address) }
  def household_cell(user) = user_row(user).css("td")[3].text.squish
  def role_cell(user) = user_row(user).css("td")[2].text.squish
  def copies_cell(user) = user_row(user).css("td")[4].text.strip
  def under_name(user) = user_row(user).at_css(".c-table__sub").text.squish

  # One listed household a row: its name, its members and its household copies.
  def household_rows
    main.css(".c-admin__households tbody tr").map do |row|
      name, members, copies = row.css("td")
      [ name.at_css("div").xpath("text()").text.strip, members.text.squish, copies.text.strip ]
    end
  end

  # A household of +names+, the first its manager, joined in that order.
  def household_of(*names)
    owner = create(:user, name: names.first)
    [ owner, *names.drop(1).map { join_household(create(:user, name: it), of: owner) } ]
  end

  describe "the users table" do
    let!(:pair) { household_of("Ada", "Sam") }
    let!(:bo) { create(:user, name: "Bo") }

    before { get admin_users_path }

    it "names each user's household (AC-1.1)", :aggregate_failures do
      expect(users_table.css("th").map { it.text.squish }).to eq(%w[Name Email Role Household Copies Actions])
      pair.each do |user|
        expect(household_cell(user)).to eq("Ada's household")
        expect(under_name(user)).to eq("#{user.email_address} · User · Ada's household")
      end
    end

    it "marks a user who is alone in their household, and no other (AC-1.1)", :aggregate_failures do
      expect(household_cell(bo)).to eq("Bo's household · only member")
      expect(under_name(bo)).to eq("#{bo.email_address} · User · Bo's household · only member")
      expect(users_table.text.scan("only member").size).to eq(4) # Bo's and the admin's, in the column and under the name
    end

    it "calls a user without the admin flag \"User\", never \"Member\" (AC-1.6)", :aggregate_failures do
      expect([ role_cell(pair.last), role_cell(admin) ]).to eq(%w[User Admin])
      expect(users_table.css("td, .c-table__sub").map { it.text.squish }).to all(satisfy { !it.match?(/\bMember\b/) })
    end
  end

  describe "the Households table" do
    context "with households of three and of one that had company" do
      let!(:trio) { household_of("Zed", "Amy", "Noor") }
      let(:zed) { trio.first }

      before do
        shared = household_collection_of(zed)
        create(:lot, account: shared, quantity: 1200)
        create_lot_in_zone(create(:deck, account: shared), "main", quantity: 4)
        create(:lot, account: zed.account, quantity: 7)
        create(:user, name: "Cy").membership.household.ensure_shared_account!
        create(:user, name: "Bo")
        get admin_users_path
      end

      it "has a row for each, by name, with its members as they joined and its copies (AC-1.2)", :aggregate_failures do
        expect(main.css(".c-admin__households h2").map(&:text)).to eq([ "Households" ])
        expect(main.css(".c-admin__households th").map { it.text.squish }).to eq([ "Household", "Members", "Household copies" ])
        expect(household_rows).to eq([ [ "Cy's household", "Cy", "0" ], [ "Zed's household", "Zed, Amy and Noor", "1,204" ] ])
      end

      it "repeats the members under the name, and leaves each user's own copies alone (AC-1.2)", :aggregate_failures do
        expect(main.at_css(".c-admin__households tbody tr:last-child .c-table__sub").text.squish).to eq("Zed, Amy and Noor")
        expect(trio.map { copies_cell(it) }).to eq([ "7", "0", "0" ])
      end
    end

    it "is absent while no household has a household collection (AC-1.3)", :aggregate_failures do
      create(:user, name: "Bo")

      get admin_users_path

      expect(main.css(".c-admin__households, h2")).to be_empty
    end

    it "tells two households with one name apart by their members (AC-1.4)", :aggregate_failures do
      household_of("Ada", "Sam")
      second = household_of("Ada", "Noor")
      alone = create(:user, name: "Ada")
      create(:lot, account: household_collection_of(second.first), quantity: 2)

      get admin_users_path

      expect(household_rows).to eq([ [ "Ada's household", "Ada and Sam", "0" ], [ "Ada's household", "Ada and Noor", "2" ] ])
      expect([ household_cell(second.first), household_cell(alone) ]).to eq([ "Ada's household", "Ada's household · only member" ])
    end

    context "with a place, a deck, a proxy and a wish in a household collection" do
      let(:shared) { household_collection_of(household_of("Ada", "Sam").first) }
      # What the collection holds, by the names the page must not say.
      let!(:held) do
        deck = create(:deck, account: shared, name: "Izzet Tempo", format: "modern")
        lot = create_lot_in_zone(deck, "main", quantity: 4)
        proxy = create(:deck_proxy, zone: deck.zone(Catalog::Formats::CONSIDERING), quantity: 3)
        wish = create(:wish, account: shared, entry: create(:mtg_printing).entry, quantity: 5)
        create(:location, account: shared, name: "Shelf box")
        [ "Shelf box", "Izzet Tempo", lot.entry.name, proxy.entry.name, wish.entry.name ]
      end

      before { get admin_users_path }

      it "counts the copies, and not the proxies or the wish (AC-1.5)" do
        expect(household_rows).to eq([ [ "Ada's household", "Ada and Sam", "4" ] ])
      end

      it "shows none of them by name, and links only to the users' pages (AC-1.5)", :aggregate_failures do
        [ *held, "Modern", "Considering", "Deck", "Wish", "Proxy" ].each { |word| expect(main.text).not_to include(word), "the page shows #{word.inspect}" }
        expect(main.css("a").map { it["href"] }).to all(start_with(admin_users_path))
      end
    end

    it "orders households by name without regard to case, letters outside ASCII included (decision 3)" do
      [ "Émile", "Zed", "ada", "élan", "Bea" ].each do |name|
        user = create(:user)
        user.membership.household.update!(name:)
        user.membership.household.ensure_shared_account!
      end

      get admin_users_path

      expect(household_rows.map(&:first)).to eq([ "ada", "Bea", "Zed", "élan", "Émile" ])
    end

    # Read apart, a join or a delete that commits between the reads would leave a user with no household to name.
    it "reads each user with their membership and household in one statement", :aggregate_failures do
      household_of("Ada", "Sam")
      statements = []
      collect = ->(*, payload) { statements << payload[:sql] if payload[:sql].match?(/FROM "users"/) }

      ActiveSupport::Notifications.subscribed(collect, "sql.active_record") { get admin_users_path }

      expect(statements.grep(/JOIN "memberships".+JOIN "households"/).size).to eq(1)
    end

    it "runs the same number of queries however many users and households there are (AC-1.8)", :aggregate_failures do
      create(:user, name: "Bo")
      household_of("Ada", "Sam")
      get admin_users_path # the first request makes the instance's settings row
      few = count_queries { get admin_users_path }

      3.times { create(:user) }
      2.times { create(:lot, account: household_collection_of(household_of("Owner #{it}", "Second #{it}", "Third #{it}").first)) }

      expect(count_queries { get admin_users_path }).to eq(few)
      expect(household_rows.size).to eq(3)
    end
  end

  it "answers a household's manager who is not an admin with 404 (AC-1.7)", :aggregate_failures do
    ada, sam = household_of("Ada", "Sam")
    delete session_path
    sign_in_as(ada)

    [ admin_users_path, new_admin_user_deletion_path(sam) ].each do |path|
      get path
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "what a delete says about the household" do
    def confirmation = main.at_css(".c-confirm p").text.squish

    def words(name, copies, *household)
      [ "This permanently deletes #{name}'s account and all #{copies} copies in their collection.", *household, "It can't be undone." ].join(" ")
    end

    it "says the household goes with its only member, and it does (AC-2.1)", :aggregate_failures do
      bo = create(:user, name: "Bo")
      household = bo.membership.household
      create(:lot, account: bo.account, quantity: 2)
      get new_admin_user_deletion_path(bo)
      expect(confirmation).to eq(words("Bo", 2, "Bo is the only member of Bo's household, so the household is deleted too."))

      delete admin_user_path(bo)
      expect([ flash[:notice], User.exists?(bo.id), Household.exists?(household.id) ]).to eq([ "Deleted Bo's account.", false, false ])
      expect_household_invariants!
    end

    context "when the manager of a household of two has left the other in it" do
      let(:pair) { household_of("Ada", "Sam") }
      let(:sam) { pair.last }
      let!(:shared) { household_collection_of(pair.first) }

      before do
        Membership.find_by!(user: sam).update!(role: :manager)
        Household::Leaving.new(user: pair.first).leave!
      end

      it "names the household by its stored name and deletes it with its empty collection (AC-2.1)", :aggregate_failures do
        expect(Membership.where(household_id: shared.household_id).pluck(:user_id)).to eq([ sam.id ])
        get new_admin_user_deletion_path(sam)
        expect(confirmation).to eq(words("Sam", 0, "Sam is the only member of Ada's household, so the household is deleted too."))

        delete admin_user_path(sam)
        expect([ Household.exists?(shared.household_id), Account.exists?(shared.id) ]).to eq([ false, false ])
        expect_household_invariants!
      end
    end

    it "says nothing of the household for a member of one with others, and keeps it (AC-2.2)", :aggregate_failures do
      ada, sam = household_of("Ada", "Sam")
      shared = household_collection_of(ada)
      get new_admin_user_deletion_path(sam)
      expect(confirmation).to eq(words("Sam", 0))

      delete admin_user_path(sam)
      expect([ Household.find(shared.household_id).users, Account.exists?(shared.id) ]).to eq([ [ ada ], true ])
    end

    it "says nothing of the household for a manager beside another, and keeps it (AC-2.2)", :aggregate_failures do
      ada, sam = household_of("Ada", "Sam")
      Membership.find_by!(user: sam).update!(role: :manager)
      household = Membership.find_by!(user: ada).household
      get new_admin_user_deletion_path(ada)
      expect(confirmation).to eq(words("Ada", 0))

      delete admin_user_path(ada)
      expect([ flash[:alert], household.reload.users ]).to eq([ nil, [ sam ] ])
      expect_household_invariants!
    end

    context "when an only member's household collection holds a place and no copy" do
      let(:bo) { create(:user, name: "Bo") }

      before { create(:location, account: bo.membership.household.ensure_shared_account!) }

      it "shows no copies for it (AC-2.3)" do
        get admin_users_path

        expect(household_rows).to eq([ [ "Bo's household", "Bo", "0" ] ])
      end

      it "keeps refusing the delete in spec 123's words (AC-2.3)", :aggregate_failures do
        get new_admin_user_deletion_path(bo)
        expect(main.css("h1, p").map { it.text.squish })
          .to eq([ "Bo can't be deleted yet", "Bo is the only member of a household whose household collection isn't empty." ])
        expect { delete admin_user_path(bo) }.not_to change { [ User.count, Household.count, Account.count ] }
      end
    end
  end
end

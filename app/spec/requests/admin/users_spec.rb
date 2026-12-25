require "rails_helper"

RSpec.describe "User administration", type: :request do
  let!(:admin) { create(:admin, name: "Ann") }

  context "when signed in as an admin" do
    before { sign_in_as(admin) }

    it "lists users with their details, copy counts and the sign-up setting", :aggregate_failures do
      bo = create(:user, name: "Bo", email_address: "bo@example.test")
      create(:lot, account: bo.account, quantity: 3)
      get admin_users_path
      expect(response.body).to include("Users and sign-up", "Bo", "bo@example.test", "Sign-up is closed", '<td class="is-num">3</td>')
    end

    it "shows no deck, zone, format or deck count for an account with decks, and counts a zone's copies as copies (spec 062 AC-9.8)", :aggregate_failures do
      bo = create(:user, name: "Bo", email_address: "bo@example.test")
      create(:lot, account: bo.account, quantity: 3)
      deck = create(:deck, account: bo.account, name: "Izzet Tempo", format: "modern")
      create_lot_in_zone(deck, "main", quantity: 4)
      create_lot_in_zone(deck, Catalog::Formats::CONSIDERING, quantity: 2)
      words = [ "Izzet Tempo", "Modern", "Sideboard", "Considering", "Main", "Deck" ]

      [ admin_users_path, admin_catalog_path, admin_price_refreshes_path, admin_jobs_path ].each do |path|
        get path
        expect(response).to have_http_status(:ok)
        text = Nokogiri::HTML5(response.body).at_css("main").text
        words.each { |word| expect(text).not_to include(word), "#{path} shows #{word.inspect}" }
      end
      get admin_users_path
      expect(response.body).to include('<td class="is-num">9</td>') # 3 unplaced and 6 in zones: a lot in a zone is a lot
    end

    it "links to user administration from the avatar menu and the More page", :aggregate_failures do
      get collection_path
      expect(response.body[%r{<details class="c-menu".*?</details>}m]).to include(%(href="#{admin_users_path}"))
      get more_path
      expect(response.body).to include("Users and sign-up")
    end

    it "uses the page head on the user forms and the detail page layout on the deletion page", :aggregate_failures do
      bo = create(:user)
      [ new_admin_user_path, edit_admin_user_path(bo) ].each do |path|
        get path
        expect(response.body).to include('<div class="c-pagehead">'), "#{path} has no page head"
      end
      get new_admin_user_deletion_path(bo)
      expect(response.body).to include('<main class="c-main c-page c-household">') # it wraps a long name (spec 131)
    end

    it "opens sign-up" do
      patch admin_sign_up_setting_path, params: { sign_up_open: "1" }
      expect(InstanceSetting.current).to be_sign_up_open
    end

    it "creates a user who can sign in, with the admin flag set explicitly", :aggregate_failures do
      post admin_users_path, params: { user: { name: "Bo", email_address: "bo@example.test", password: "another long secret", admin: "1" } }
      expect(response).to redirect_to(admin_users_path)
      bo = User.find_by(email_address: "bo@example.test")
      expect([ bo.authenticate("another long secret").present?, bo.admin? ]).to eq([ true, true ])
    end

    it "shows and takes no currency, starting a new account at the default (spec 038 AC-2.3, AC-3.1)", :aggregate_failures do
      allow(Rails.configuration.x).to receive(:default_currency).and_return(WyrmsHoard::Currency.fetch!("EUR"))
      get admin_users_path
      expect(Nokogiri::HTML5(response.body).at_css("main").text).not_to match(/currency|USD|EUR/i)
      post admin_users_path, params: { user: { name: "Bo", email_address: "bo@example.test", password: "another long secret", currency: "JPY" } }
      expect(User.find_by!(email_address: "bo@example.test").account.currency).to eq("EUR")
    end

    it "links an invalid email field to its message", :aggregate_failures do
      post admin_users_path, params: { user: { name: "Bo", email_address: "", password: "another long secret" } }
      expect(response).to have_http_status(:unprocessable_content)
      page = Nokogiri::HTML5(response.body)
      ids = page.at_css('[name="user[email_address]"]')["aria-describedby"].to_s.split
      expect(ids.map { |id| page.at_css("##{id}")&.text }.join(" ")).to include("Email")
      expect(page.at_css('[name="user[name]"]')["aria-describedby"]).to be_nil
      expect(page.css(".field_with_errors")).to be_empty
    end

    it "edits a user's name and email" do
      bo = create(:user)
      patch admin_user_path(bo), params: { user: { name: "Bo B", email_address: "bo.b@example.test", password: "" } }
      expect(bo.reload.slice(:name, :email_address).values).to eq([ "Bo B", "bo.b@example.test" ])
    end

    it "sets a new password that replaces the old one and ends the user's sessions", :aggregate_failures do
      bo = create(:user)
      bo.sessions.create!
      patch admin_user_path(bo), params: { user: { name: bo.name, email_address: bo.email_address, password: "brand new password" } }
      expect(bo.reload.authenticate("correct horse battery")).to be(false)
      expect(bo.sessions).to be_empty
    end

    # One write (#571): a new password is never stored while the sessions it should end stay alive.
    it "saves nothing when the sessions can't be ended after a new password", :aggregate_failures do
      bo = create(:user)
      session = bo.sessions.create!
      allow(User).to receive(:find).and_wrap_original do |find, *args|
        find.call(*args).tap { |user| allow(user).to receive(:end_sessions!).and_raise(ActiveRecord::StatementTimeout) }
      end

      expect { patch admin_user_path(bo), params: { user: { name: "Bo B", email_address: bo.email_address, password: "brand new password" } } }
        .to raise_error(ActiveRecord::StatementTimeout)

      expect(User.where(id: bo.id).pick(:name, :password_digest)).to eq([ bo.name, bo.password_digest ])
      expect(Session.where(id: session.id)).to exist
    end

    it "deletes another user with their lots and sessions after confirmation, leaving others alone", :aggregate_failures do
      bo = create(:user, name: "Bo")
      create(:lot, account: bo.account, quantity: 2)
      bo.sessions.create!
      kept = create(:lot, account: admin.account)
      get new_admin_user_deletion_path(bo)
      expect(Nokogiri::HTML5(response.body).at_css(".c-confirm p").text.squish).to eq("This permanently deletes Bo's account and all 2 " \
        "copies in their collection. Bo is the only member of Bo's household, so the household is deleted too. It can't be undone.")
      expect { delete admin_user_path(bo) }
        .to change(User, :count).by(-1).and change(Account, :count).by(-1).and change(Lot, :count).by(-1).and change(Session, :count).by(-1)
      expect(kept.reload.quantity).to eq(1)
    end

    it "refuses to delete yourself or demote the only admin", :aggregate_failures do
      delete admin_user_path(admin)
      expect(User.exists?(admin.id)).to be(true)
      expect(flash[:alert]).to eq("You can't delete your own account.")

      patch admin_user_path(admin), params: { user: { name: "Ann", email_address: admin.email_address, admin: "0" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(admin.reload).to be_admin
      page = Nokogiri::HTML5(response.body)
      expect(page.at_css("#admin-error").text).to eq("Admin can't be removed: Wyrm's Hoard needs at least one admin.")
      expect(page.css(".field_with_errors")).to be_empty
      expect(response.body).to include("Wyrm&#39;s Hoard needs at least one admin.")
    end
  end

  context "with a household of two, signed in as an admin (spec 120 decision 14)" do
    let(:ada) { create(:user, name: "Ada") }
    let!(:sam) { join_household(create(:user, name: "Sam"), of: ada) }
    let(:words) { "Ada is the only manager of a household with Sam, and a household needs a manager." }

    before { sign_in_as(admin) }

    def rows = [ User.count, Account.count, Membership.count, Household.count ]
    def main = Nokogiri::HTML5(response.body).at_css("main.c-main.c-page.c-household")

    it "says on the removal page why the only manager can't be deleted, with no button (AC-4.1)", :aggregate_failures do
      get new_admin_user_deletion_path(ada)

      expect(response).to have_http_status(:ok)
      expect(main.at_css("h1").text).to eq("Ada can't be deleted yet")
      expect(main.css("p").map { it.text.squish }).to eq([ words ])
      expect(main.css("a.c-btn--secondary").map { [ it.text, it["href"] ] }).to eq([ [ "Back to users", admin_users_path ] ])
      expect(main.css("button, form")).to be_empty
      expect(main.text).not_to include("copies")
    end

    it "refuses with words and deletes nothing when the delete arrives anyway (AC-4.1)", :aggregate_failures do
      expect { delete admin_user_path(ada) }.not_to change { rows }

      expect(response).to redirect_to(admin_users_path).and have_http_status(:see_other)
      expect(flash[:alert]).to eq(words)
    end

    it "deletes a plain member and keeps the household (AC-4.2)", :aggregate_failures do
      household = ada.membership.reload.household

      delete admin_user_path(sam)

      expect([ User.exists?(sam.id), Account.exists?(sam.account_id), Membership.exists?(user_id: sam.id) ]).to all(be(false))
      expect(household.reload).to have_attributes(name: "Ada's household", users: [ ada ])
    end

    it "leaves no household and no account when the members are deleted one by one (spec 123 AC-6.4)", :aggregate_failures do
      shared = household_collection_of(ada)

      delete admin_user_path(sam)
      expect(Account.exists?(shared.id)).to be(true)
      delete admin_user_path(ada)

      expect([ Account.exists?(shared.id), Household.exists?(shared.household_id) ]).to eq([ false, false ])
      expect(Account.pluck(:id)).to eq([ admin.account_id ])
      expect_household_invariants!
    end

    it "deletes the manager once no one else is left, with the household and its code (AC-4.2, AC-4.7)", :aggregate_failures do
      household = ada.membership.reload.household
      invitation_code_for(ada)

      delete admin_user_path(sam)
      delete admin_user_path(ada)

      expect([ User.exists?(ada.id), Household.exists?(household.id), Household::Invitation.count ]).to eq([ false, false, 0 ])
      expect_household_invariants!
    end

    # Signs in as +user+ for the block, then as the admin again.
    def signed_in_as(user)
      delete session_path # signing in while signed in only redirects
      sign_in_as(user)
      yield
      delete session_path
      sign_in_as(admin)
    end

    it "lets an admin delete a manager once the others are removed (spec 122 AC-4.1)", :aggregate_failures do
      household = ada.membership.reload.household
      invitation_code_for(ada)
      signed_in_as(ada) { delete household_member_path(sam.id) }

      delete admin_user_path(ada)

      expect(flash[:alert]).to be_nil
      expect([ User.exists?(ada.id), Household.exists?(household.id), Household::Invitation.count, User.exists?(sam.id) ])
        .to eq([ false, false, 0, true ])
      expect_household_invariants!
    end

    it "deletes a removed member, or a leaver, with their new household only (spec 122 AC-4.2)", :aggregate_failures do
      noor = join_household(create(:user, name: "Noor"), of: ada)
      household = ada.membership.reload.household
      signed_in_as(ada) { delete household_member_path(sam.id) }
      signed_in_as(noor) { delete household_membership_path }
      departed = [ sam, noor ].map { Membership.find_by!(user_id: it.id) }

      [ sam, noor ].each { delete admin_user_path(it) }

      expect(User.where(id: [ sam.id, noor.id ])).to be_empty
      expect(Account.where(id: [ sam.account_id, noor.account_id ])).to be_empty
      expect([ Membership.where(id: departed.map(&:id)), Household.where(id: departed.map(&:household_id)) ]).to all(be_empty)
      expect(household.reload).to have_attributes(name: "Ada's household", users: [ ada ])
      expect_household_invariants!
    end

    it "takes no removal notice from a request (spec 122)", :aggregate_failures do
      patch admin_user_path(sam),
        params: { user: { name: "Sam B", email_address: sam.email_address, password: "", removed_from_household: "Elsewhere" } }

      expect(sam.reload).to have_attributes(name: "Sam B", removed_from_household: nil)
    end
  end

  context "with the only member of a household whose collection holds something (spec 123 AC-6.4, AC-9.3)" do
    let(:ada) { create(:user, name: "Ada") }
    let(:shared) { ada.membership.household.ensure_shared_account! }
    let!(:held) { create(:lot, account: shared, quantity: 3) }
    let(:words) { "Ada is the only member of a household whose household collection isn't empty." }

    before { sign_in_as(admin) }

    def rows = [ User.count, Account.count, Membership.count, Household.count, Lot.count ]
    def main = Nokogiri::HTML5(response.body).at_css("main.c-main.c-page.c-household")

    it "says on the removal page why they can't be deleted yet, with no delete button", :aggregate_failures do
      get new_admin_user_deletion_path(ada)

      expect(response).to have_http_status(:ok)
      expect(main.at_css("h1").text).to eq("Ada can't be deleted yet")
      expect(main.css("p").map { it.text.squish }).to eq([ words ])
      expect(main.css("a.c-btn--secondary").map { [ it.text, it["href"] ] }).to eq([ [ "Back to users", admin_users_path ] ])
      expect(main.css("button, form")).to be_empty
      expect(main.text).not_to include("copies")
    end

    it "writes nothing and says the sentence when the delete is sent anyway", :aggregate_failures do
      expect { delete admin_user_path(ada) }.not_to change { rows }

      expect(response).to redirect_to(admin_users_path).and have_http_status(:see_other)
      expect(flash[:alert]).to eq(words)
    end

    it "deletes the user, the household and the empty collection once the collection is emptied", :aggregate_failures do
      held.destroy!

      get new_admin_user_deletion_path(ada)
      expect(response.body).to include("Delete Ada?")
      delete admin_user_path(ada)

      expect(flash[:alert]).to be_nil
      expect([ User.exists?(ada.id), Household.exists?(shared.household_id), Account.exists?(shared.id) ]).to eq([ false, false, false ])
      expect_household_invariants!
    end

    it "lists users in the users table with their own copies, the household collection no row of it (spec 123 AC-1.4)", :aggregate_failures do
      create(:lot, account: ada.account, quantity: 2)

      get admin_users_path

      table = Nokogiri::HTML5(response.body).at_css("main table")
      expect(table.css("tbody tr").size).to eq(2) # Ann and Ada: the household collection is no row
      expect(table.css("td.is-num").map { it.text.strip }).to contain_exactly("0", "2")
    end
  end

  # The refusal is worded after the model's transaction has ended, so the household can have changed by then (#577).
  context "when the household changes between a refused delete and the words for it (#577)" do
    let(:ada) { create(:user, name: "Ada") }
    let(:words) { "Ada's household changed just now, so nothing was deleted. Try again." }

    before { sign_in_as(admin) }

    def alert = Nokogiri::HTML5(response.body).at_css(".c-status__message--alert")

    def rows = [ User.count, Account.count, Membership.count, Household.count, Lot.count ]

    # Runs +change+ once the delete has been refused and before the controller words the refusal.
    def after_refusal(change)
      allow(User).to receive(:find).and_wrap_original do |find, *args|
        find.call(*args).tap do |user|
          allow(user).to receive(:destroy).and_wrap_original { |destroy| destroy.call.tap { change.call } }
        end
      end
    end

    # A change may add or remove rows of its own, so "nothing was deleted" is the user, their account and their membership
    # still being there.
    def expect_nothing_deleted
      expect(response).to redirect_to(admin_users_path).and have_http_status(:see_other)
      expect(flash[:alert]).to eq(words)
      expect([ User.exists?(ada.id), Account.exists?(ada.account_id), Membership.exists?(user_id: ada.id) ]).to all(be(true))
      expect_household_invariants!
    end

    it "asks the admin to try again when the other member has left", :aggregate_failures do
      sam = join_household(create(:user, name: "Sam"), of: ada)
      after_refusal(-> { Household::Leaving.new(user: User.find_by!(id: sam.id)).leave! })

      delete admin_user_path(ada)

      expect_nothing_deleted
    end

    it "asks the admin to try again when the user has made the other member a manager", :aggregate_failures do
      sam = join_household(create(:user, name: "Sam"), of: ada)
      after_refusal(-> { Household::Roles.new(user: User.find_by!(id: ada.id)).promote!(sam.id) })

      expect { delete admin_user_path(ada) }.not_to change { rows }

      expect_nothing_deleted
    end

    it "asks the admin to try again when the household collection has been emptied", :aggregate_failures do
      held = create(:lot, account: ada.membership.household.ensure_shared_account!)
      after_refusal(-> { held.destroy! })

      delete admin_user_path(ada)

      expect_nothing_deleted
    end

    # A collection's refusal comes before anything has read the user's household, so it is read while the delete is refused.
    it "names the household that refused, though another admin has deleted the user since", :aggregate_failures do
      held = create(:lot, account: ada.membership.household.ensure_shared_account!)
      after_refusal(lambda do
        held.destroy!
        User.find_by!(id: ada.id).destroy!
      end)

      delete admin_user_path(ada)

      expect(response).to redirect_to(admin_users_path).and have_http_status(:see_other)
      expect(flash[:alert]).to eq(words)
    end

    it "names the household that refused, though the user has joined another since", :aggregate_failures do
      noor = create(:user, name: "Noor")
      held = create(:lot, account: ada.membership.household.ensure_shared_account!)
      after_refusal(lambda do
        held.destroy!
        join_household(User.find_by!(id: ada.id), of: noor)
      end)

      delete admin_user_path(ada)

      expect(flash[:alert]).to eq(words)
      expect(User.exists?(ada.id)).to be(true)
    end

    it "names the household by its stored name, which the users page shows as text", :aggregate_failures do
      sam = join_household(create(:user, name: "Sam"), of: ada)
      ada.membership.reload.household.update!(name: "The <b>Vault</b>")
      after_refusal(-> { Household::Leaving.new(user: User.find_by!(id: sam.id)).leave! })

      delete admin_user_path(ada)
      follow_redirect!

      expect(alert.text).to eq("The <b>Vault</b> changed just now, so nothing was deleted. Try again.")
      expect(alert.css("b")).to be_empty
    end

    it "raises for a refusal that is neither of the two, as before", :aggregate_failures do
      bo = create(:user, name: "Bo")
      allow(User).to receive(:find).and_wrap_original do |find, *args|
        find.call(*args).tap { |user| allow(user).to receive(:destroy).and_return(false) }
      end

      expect { delete admin_user_path(bo) }.to raise_error(ActiveRecord::RecordNotDestroyed)
      expect(User.exists?(bo.id)).to be(true)
    end
  end

  context "when signed in as a member" do
    before { sign_in_as(create(:user)) }

    it "returns 404 for every admin page and action", :aggregate_failures do
      [ -> { get admin_users_path }, -> { get new_admin_user_path }, -> { get edit_admin_user_path(admin) },
        -> { get new_admin_user_deletion_path(admin) }, -> { post admin_users_path, params: { user: { name: "X" } } },
        -> { patch admin_user_path(admin), params: { user: { name: "X" } } }, -> { delete admin_user_path(admin) },
        -> { patch admin_sign_up_setting_path, params: { sign_up_open: "1" } } ].each do |request|
        instance_exec(&request)
        expect(response).to have_http_status(:not_found)
      end
      expect(InstanceSetting.current).not_to be_sign_up_open
    end

    it "doesn't show the admin link" do
      get more_path
      expect(response.body).not_to include("Users and sign-up")
    end
  end
end

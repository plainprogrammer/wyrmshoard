require "rails_helper"

# Spec 148: a name nobody can see is refused wherever a name is written, and a name stored before the rule blocks nothing.
RSpec.describe "Names that can be seen", type: :request do
  let(:password) { AuthenticationHelpers::PASSWORD }

  # Names that show something and hold invisible characters: an emoji joined with U+200D, a Persian name with U+200C, a
  # zero-width space between letters and a direction mark at an end.
  let(:kept_names) { [ "\u{1F468}\u200D\u{1F4BB}", "\u0645\u06CC\u200C\u062E\u0648\u0627\u0647\u0645", "A\u200Bda \u2764\uFE0F", "Ada\u200E" ] }

  def html = Nokogiri::HTML5(response.body)
  def name_error(id = "name-error") = html.at_css("##{id}")&.text&.squish
  def rows = [ User, Account, Membership, Household ].map { |model| model.order(:id).map(&:attributes) }
  def stored_name(record) = record.class.find(record.id).name

  def direction_sentence(subject) = "#{subject} can't contain hidden text direction characters. Type it again rather than pasting."

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  def sign_up(user)
    post registration_path, params: { user: { email_address: "ann@example.test", password:, password_confirmation: password }.merge(user) }
  end

  describe "signing up" do
    it "stores a name without the spaces and paste leftovers at its ends (AC-1.1, AC-4.1)", :aggregate_failures do
      sign_up(name: "\uFEFF\u00A0Ann\u3000\u200B")

      expect([ User.sole.name, Household.sole.name ]).to eq([ "Ann", "Ann's household" ])
    end

    it "stores a name with invisible characters in it as typed (AC-2.3, AC-4.2, AC-5.3)" do
      sign_up(name: kept_names.first)

      expect(User.sole.name).to eq(kept_names.first)
    end

    { "a name that shows nothing (AC-2.1)" => [ { name: "\u200B\u3164" }, "Name can't be blank" ],
      "no name at all (AC-2.4)" => [ {}, "Name can't be blank" ],
      "a control character (AC-3.1)" => [ { name: "A\u0000nn" }, "Name can't contain control characters" ],
      "a direction control (AC-5.1)" => [ { name: "Ann\u202E" }, "Name can't contain hidden text direction characters. Type it again rather than pasting." ] }.each do |what, (sent, message)|
      it "answers 422 to #{what}, and makes nothing", :aggregate_failures do
        expect { sign_up(sent) }.not_to change { rows }
        expect([ response.status, name_error ]).to eq([ 422, message ])
      end
    end
  end

  describe "an admin's forms" do
    let(:admin) { create(:admin, name: "Root") }
    let!(:ada) { create(:user, name: "Ada") }

    before { sign_in_as(admin) }

    def add(user) = post(admin_users_path, params: { user: { email_address: "new@example.test", password: }.merge(user) })
    def edit(user, name:, **fields) = patch(admin_user_path(user), params: { user: { name:, email_address: user.email_address, password: "" }.merge(fields) })

    it "stores an added and an edited name without the spaces at its ends (AC-1.1)", :aggregate_failures do
      add(name: "\u3000Noor\u00A0")
      edit(ada, name: "\u00A0Grace\u3000")

      expect([ User.find_by!(email_address: "new@example.test").name, stored_name(ada) ]).to eq([ "Noor", "Grace" ])
    end

    { "a name that shows nothing (AC-2.1)" => [ { name: "\u2800" }, "Name can't be blank" ],
      "no name at all (AC-2.4)" => [ {}, "Name can't be blank" ],
      "a control character (AC-3.1)" => [ { name: "A\u0007" }, "Name can't contain control characters" ],
      "a direction control (AC-5.1)" => [ { name: "\u2068Ada\u2069" }, "Name can't contain hidden text direction characters. Type it again rather than pasting." ] }.each do |what, (sent, message)|
      it "answers 422 to adding #{what}, and makes nothing", :aggregate_failures do
        expect { add(sent) }.not_to change { rows }
        expect([ response.status, name_error ]).to eq([ 422, message ])
      end
    end

    { "\u{E0020}" => "Name can't be blank", "A\tda" => "Name can't contain control characters",
      "A\u2066da" => "Name can't contain hidden text direction characters. Type it again rather than pasting." }.each do |name, message|
      it "answers 422 to renaming a user to #{name.inspect}, and writes nothing (AC-2.1, AC-3.1, AC-5.1)", :aggregate_failures do
        expect { edit(ada, name:) }.not_to change { rows }
        expect([ response.status, name_error ]).to eq([ 422, message ])
      end
    end

    it "stores an edited name with invisible characters in it as typed (AC-2.3, AC-4.2, AC-5.3)" do
      stored = kept_names.map { |name| edit(ada, name:).then { stored_name(ada) } }

      expect(stored).to eq(kept_names)
    end

    it "saves a stored name the rule would refuse with a new password, the name as it was (AC-6.2)", :aggregate_failures do
      [ "\u3164", "A\u0007da", "Ada\u202E" ].each do |name|
        store_name(ada, name)

        edit(User.find(ada.id), name:, password: "another long secret")

        expect([ response.status, stored_name(ada), User.find(ada.id).authenticate("another long secret").present? ]).to eq([ 303, name, true ])
      end
    end

    [ "\u200B", "\u00A0\u3164" ].each do |name|
      it "asks for a name when the trimmed stored name is still refused, and writes nothing: #{name.inspect} (AC-6.3)", :aggregate_failures do
        store_name(ada, name)

        expect { edit(ada, name:, password: "another long secret") }.not_to change { rows }
        expect([ response.status, name_error ]).to eq([ 422, "Name can't be blank" ])
      end
    end

    it "stores a name past the model byte for byte, which the examples of stored names rely on" do
      expect(store_name(ada, "\u00A0\u200B").name).to eq("\u00A0\u200B")
    end

    it "gives a renamed borrower's loan the name as it is stored (AC-6.4)", :aggregate_failures do
      sam = join_household(create(:user, name: "Sam"), of: ada)
      store_name(sam, "\u3164")
      lend_to_zone(sam, create(:deck, account: sam.account), "main")

      edit(sam, name: "\u00A0Grace\u3000")

      expect(household_collection_of(ada).loans.sole.location.name).to eq("Grace")
    end

    it "deletes a user whose stored name, and whose household's, the rule would refuse (AC-6.8)", :aggregate_failures do
      store_name(ada, "\u3164")
      store_name(ada.membership.household, "\u3164")

      expect { delete admin_user_path(ada) }.to change(User, :count).by(-1).and change(Household, :count).by(-1)
    end
  end

  describe "a manager's rename" do
    let(:ada) { create(:user, name: "Ada") }
    let(:household) { ada.membership.household }

    before do
      join_household(create(:user, name: "Sam"), of: ada)
      sign_in_as(ada)
    end

    def rename(name) = patch(household_path, params: { household: { name: } })

    it "stores a name with invisible characters in it as typed (AC-2.3, AC-4.2, AC-5.3)" do
      stored = kept_names.map { |name| rename(name).then { stored_name(household) } }

      expect(stored).to eq(kept_names)
    end

    it "stores the name without the spaces at its ends (AC-1.1)" do
      rename("\u3000The shelf\u00A0")

      expect(stored_name(household)).to eq("The shelf")
    end

    { "\u200B\u200D" => "Enter a name.", "A\u0000da" => "A name can't contain control characters.",
      "The shelf\u202E" => "A name can't contain hidden text direction characters. Type it again rather than pasting." }.each do |name, message|
      it "answers 422 to #{name.inspect} and keeps the name (AC-2.2, AC-3.2, AC-5.2)", :aggregate_failures do
        rename(name)

        expect([ response.status, name_error("household_name-error"), stored_name(household) ]).to eq([ 422, message, "Ada's household" ])
      end
    end

    it "renames a household whose stored name the rule would refuse (AC-6.6)", :aggregate_failures do
      store_name(household, "\u3164")

      rename("The shelf")

      expect([ response.status, stored_name(household) ]).to eq([ 303, "The shelf" ])
    end
  end

  describe "the operator's command (AC-2.5)" do
    def command = User::Command.call(email: "\u200B@example.test", password:)

    it "refuses an address whose local part the rule refuses, and writes nothing, on an instance with no users", :aggregate_failures do
      InstanceSetting.current.update!(sign_up_open: true) # a first run that succeeds closes it

      expect { command }.to raise_error(ActiveRecord::RecordInvalid, /Name can't be blank/)
      expect([ User.count, Household.count, InstanceSetting.current.sign_up_open? ]).to eq([ 0, 0, true ])
    end

    it "refuses it on an instance with users, and writes nothing", :aggregate_failures do
      create(:admin)

      expect { expect { command }.to raise_error(ActiveRecord::RecordInvalid, /Name can't be blank/) }.not_to change { rows }
    end
  end

  # Spec 148 Story 6: names stored before the rule.
  describe "a user with a stored name the rule would refuse" do
    [ "\u200B", "\u3164", "A\u0007da", "Ada\u202E" ].each do |name|
      it "signs in, keeps their view and has the command set their password, the name untouched: #{name.inspect} (AC-6.1)", :aggregate_failures do
        user = store_name(create(:user, email_address: "old@example.test"), name)

        sign_in_as(user)
        get collection_path(view: "table")
        User::Command.call(email: "old@example.test", password: "another long secret")

        stored = User.find(user.id)
        expect([ stored.collection_view, stored.authenticate("another long secret").present?, stored.name ]).to eq([ "table", true, name ])
      end

      it "sets a new password from a reset link, the name untouched: #{name.inspect} (AC-6.1)", :aggregate_failures, :password_reset do
        user = store_name(create(:user), name)

        patch password_reset_path, params: { token: user.generate_token_for(:password_reset), password: "another long secret",
                                             password_confirmation: "another long secret" }

        expect([ response.status, stored_name(user), User.find(user.id).authenticate("another long secret").present? ]).to eq([ 303, name, true ])
      end
    end

    it "borrows a household copy (AC-6.5)" do
      ada = create(:user)
      sam = store_name(join_household(create(:user), of: ada), "\u3164")

      lend_to_zone(sam, create(:deck, account: sam.account), "main")

      expect(household_collection_of(ada).loans.sole.location.name).to eq("\u3164")
    end

    { "A\u0007B" => "AB's household", "\u3164" => "\u3164's household", "\u200B" => "'s household",
      "Ad\u202Ea" => "Ada's household" }.each do |name, household_name|
      it "leaves a household, and is removed from one: #{name.inspect} (AC-6.7)", :aggregate_failures do
        ada = create(:user)
        leaver = store_name(join_household(create(:user), of: ada), name)
        removed = store_name(join_household(create(:user), of: ada), name)

        switch_to(leaver)
        delete household_membership_path
        switch_to(ada)
        delete household_member_path(removed)

        expect([ leaver, removed ].map { Membership.find_by!(user: it).household.name }).to eq([ household_name ] * 2)
      end
    end

    # Applies a file whose profile asks for the table view, which saves the user as the apply's last step.
    def import_changing_the_view(user)
      profile = { "name" => "Sam", "email_address" => user.email_address, "collection_view" => "table" }
      upload = store_import!(account: user.account, data: import_file(user, [ import_row(import_printing) ], profile:))
      CollectionImport::Apply.new(account: user.account, fingerprint: upload.fingerprint, confirmed: true).call
    end

    # The saves that must go on working: a join, a promotion, a return, an import that changes the view and an export.
    it "joins, is promoted, returns a copy, imports and exports, in a household with such a name (AC-6.8)", :aggregate_failures do
      ada = store_name(create(:user), "\u3164")
      store_name(ada.membership.household, "\u3164")
      sam = join_household(store_name(create(:user), "\u3164"), of: ada)

      Household::Roles.new(user: ada).promote!(sam.id)
      lend_to_zone(sam, create(:deck, account: sam.account), "main")
      shared = household_collection_of(ada)
      Loan::Returning.new(household: shared, picks: [ [ shared.lots.borrowed.sole, 1 ] ]).call!
      import_changing_the_view(User.find(sam.id))
      switch_to(User.find(sam.id))
      use_household_collection(sam)
      get collection_export_path, params: drawn_for_household

      expect(User.find(sam.id)).to have_attributes(collection_view: "table", name: "\u3164")
      expect([ Membership.find_by!(user: sam).role, shared.lots.borrowed.count, response.status ]).to eq([ "manager", 0, 200 ])
      expect(JSON.parse(response.body).dig("profile", "household_name")).to eq("\u3164")
    end
  end
end

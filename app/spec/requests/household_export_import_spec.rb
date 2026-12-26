require "rails_helper"

# Spec 123 decisions 12 and 13, Q3 and Q4: export and import work in the working collection. The household
# collection's file names the household and no member, and a file of either kind can be applied to either collection.
RSpec.describe "Export and import of the household collection", type: :request do
  let(:ada) { create(:user, name: "Ada Lovelace", email_address: "ada.lovelace@example.test") }
  let!(:sam) { join_household(create(:user, name: "Sam Porter", email_address: "sam.porter@example.test"), of: ada) }
  let!(:card) { import_printing(name: "Serra Angel") }

  def shared = @shared ||= household_collection_of(ada)

  def as(user, household: true)
    delete session_path
    sign_in_as(user)
    household ? use_household_collection(user) : use_own_collection(user)
  end

  def kind(household) = household ? drawn_for_household : drawn_for_own
  def html = Nokogiri::HTML5(response.body)
  def shown = html.at_css("main").text.squish

  # One of each thing a collection holds, marked so that a test can tell whose it is.
  def fill(account, mark, currency: "USD")
    account.update!(currency:)
    place = create(:location, account:, name: "#{mark} binder")
    deck = create(:deck, account:, name: "#{mark} deck")
    create(:lot, account:, entry: card, location: place, quantity: 2, finish: "nonfoil", price_paid_cents: 125)
    create(:lot, account:, entry: card, location: deck.zone("main"), quantity: 1, finish: "foil")
    create(:deck_proxy, account:, zone: deck.zone("sideboard"), entry: card, quantity: 3)
    create(:wish, account:, entry: card, quantity: 4, note: "#{mark} note")
  end

  def export(household: true)
    get collection_export_path, params: kind(household)
    expect(response).to have_http_status(:ok)
    response.body
  end

  def preview(data, household: true)
    post collection_import_preview_path, params: { export_file: import_upload_file(data), **kind(household) }
  end

  def apply(household: true)
    fingerprint = html.at_css("input[name=fingerprint]")["value"]
    post collection_import_path, params: { fingerprint:, confirm_removal: "1", **kind(household) }
    expect(response).to have_http_status(:see_other)
  end

  # A version 5 file of one lot of +card+, with +profile+ as given.
  def file_with(profile, quantity: 7)
    import_file_v5(ada, [ import_row(card, quantity:, location: nil) ], profile:)
  end

  def household_profile(name = "Number Nine") = { "household_name" => name }
  def persons_profile(view: "grid") = { "name" => "Grace Example", "email_address" => "grace@example.test", "collection_view" => view }

  def quantities(account) = account.lots.order(:quantity).pluck(:quantity)
  def identity_of(user) = user.reload.attributes.slice("name", "email_address", "collection_view")

  describe "the household collection's file (AC-7.1)" do
    before do
      Membership.find_by!(user: ada).household.update!(name: "Number Nine")
      fill(shared, "Shared", currency: "EUR")
      fill(ada.account, "Own")
      as(ada)
    end

    it "holds it and no member", :aggregate_failures do
      body = travel_to(Time.utc(2026, 12, 24, 23, 59, 59)) { export }
      file = JSON.parse(body)

      expect(response.headers["Content-Disposition"]).to start_with('attachment; filename="collector-export-household-2026-12-24.json"')
      expect(ExportFormatRules.problems(body)).to eq([])
      expect(JSONSchemer.schema(ExportFormatRules.schema(5), regexp_resolver: "ecma").valid?(file)).to be(true)
      expect(file.values_at("format_version", "profile", "currency")).to eq([ 5, { "household_name" => "Number Nine" }, "EUR" ])
      expect(file["locations"]).to eq([ { "name" => "Shared binder" } ])
      expect(file["decks"].map { it["name"] }).to eq([ "Shared deck" ])
      expect(file["proxies"].map { it.values_at("deck", "zone", "quantity") }).to eq([ [ "Shared deck", "sideboard", 3 ] ])
      expect(file["lots"].map { it.values_at("quantity", "location") }).to contain_exactly([ 2, "Shared binder" ], [ 1, { "deck" => "Shared deck", "zone" => "main" } ])
      expect(file["wishes"].map { it.values_at("quantity", "note") }).to eq([ [ 4, "Shared note" ] ])
      expect(body).not_to include("Ada", "ada.lovelace", "Sam Porter", "sam.porter", "Own binder", "Own deck", "Own note")
    end

    it "leaves a member's own file as it was, naming that member", :aggregate_failures do
      as(ada, household: false)
      file = JSON.parse(travel_to(Time.utc(2026, 12, 24, 12)) { export(household: false) })

      expect(response.headers["Content-Disposition"]).to start_with('attachment; filename="collector-export-2026-12-24.json"')
      expect(file["profile"]).to eq("name" => "Ada Lovelace", "email_address" => "ada.lovelace@example.test", "collection_view" => "grid")
    end
  end

  it "round trips into an empty household collection (AC-7.2)", :aggregate_failures do
    fill(shared, "Shared", currency: "EUR")
    as(ada)
    first = export

    # Another household of the same name, whose collection holds nothing yet: an import applies no name.
    other, = household_of_two
    Membership.find_by!(user: other).household.update!(name: Membership.find_by!(user: ada).household.name)
    target = household_collection_of(other)
    expect(target.holds_something?).to be(false)
    as(other)
    preview(first)
    apply

    second = export
    expect(ExportFormatRules.same_collection?(JSON.parse(first), JSON.parse(second))).to be(true)
    expect(target.reload.currency).to eq("EUR")
    expect(target.lots.count).to eq(2)
  end

  # Spec 142 AC-7.2 and AC-7.3: a household's file says who has each borrowed lot; the member's own holds none of them.
  describe "with borrowed copies (spec 142)" do
    before do
      place = create(:location, account: shared, name: "Binder")
      loan = create(:loan, member: sam, from_location: place)
      create(:lot, account: shared, entry: card, location: loan.location, quantity: 2, finish: "foil")
      create(:lot, account: shared, entry: card, location: place, quantity: 1, finish: "foil")
      create(:lot, account: sam.account, entry: card, quantity: 3)
    end

    it "round trips into an empty household collection, borrowed by name and linked to nobody (AC-7.3)", :aggregate_failures do
      as(ada)
      first = export
      other, = household_of_two
      target = household_collection_of(other)
      as(other)

      preview(first)
      apply

      second = JSON.parse(export)
      expect(ExportFormatRules.same_collection?(JSON.parse(first).merge("profile" => second["profile"]), second)).to be(true) # an import applies no name
      expect(target.loans.sole).to have_attributes(borrower_id: nil, zone_id: nil)
      expect(target.lots.free.sum(:quantity)).to eq(1)
      get collection_path(view: "table")
      expect(shown).to include("Borrowed by Sam Porter")
    end

    it "leaves them out of the borrower's own file, whose apply changes no loan (AC-7.2)", :aggregate_failures do
      as(sam, household: false)
      body = export(household: false)
      expect(JSON.parse(body)["lots"].map { it["quantity"] }).to eq([ 3 ])
      sam.account.lots.sole.update!(quantity: 1)
      loans = Loan.pluck(:id, :borrower_id, :zone_id, :from_location_id)

      preview(body, household: false)
      apply(household: false)

      expect(quantities(sam.account)).to eq([ 3 ])
      expect(Loan.pluck(:id, :borrower_id, :zone_id, :from_location_id)).to eq(loans)
      expect(shared.lots.borrowed.sum(:quantity)).to eq(2)
    end
  end

  describe "a file of either kind applies to either collection (AC-7.3)" do
    let(:other_view) { "table" }

    before do
      create(:lot, account: shared, entry: card, quantity: 2)
      create(:lot, account: sam.account, entry: card, quantity: 3)
    end

    it "replaces the collector's own collection with a household's file, saying so first", :aggregate_failures do
      as(sam, household: false)
      before = identity_of(sam)

      preview(file_with(household_profile("Ada's household")), household: false)

      expect(response).to have_http_status(:ok)
      expect(shown).to include("This file holds a household collection, “Ada's household”. Applying it replaces your collection.")
      expect(shown.to_s.scan("This file holds").size).to eq(1)
      expect(shown).not_to include("The file's name is", "The file's email address is", "Your collection view would change")

      apply(household: false)
      expect(quantities(sam.account)).to eq([ 7 ])
      expect(quantities(shared)).to eq([ 2 ])
      expect(identity_of(sam)).to eq(before)
    end

    it "replaces the household collection with a person's file, changing no member's view, name or email address", :aggregate_failures do
      as(sam)
      before = [ identity_of(ada), identity_of(sam) ]

      preview(file_with(persons_profile(view: other_view)))

      expect(shown).to include("This file holds a person's collection. Applying it replaces the household collection.")
      expect(shown).to include("The file's name is Grace Example. Importing won't change yours.", "The file's email address is grace@example.test.")
      expect(shown).not_to include("holds a household collection", "Your collection view would change")

      apply
      expect(quantities(shared)).to eq([ 7 ])
      expect(quantities(sam.account)).to eq([ 3 ])
      expect([ identity_of(ada), identity_of(sam) ]).to eq(before)
    end

    it "says nothing of whose file it is when a person's file goes to the collector's own, and changes the view there", :aggregate_failures do
      as(sam, household: false)

      preview(file_with(persons_profile(view: other_view)), household: false)

      expect(shown).not_to include("This file holds")
      expect(shown).to include("Your collection view would change to table.")

      apply(household: false)
      expect(sam.reload.attributes.values_at("name", "email_address", "collection_view")).to eq([ "Sam Porter", "sam.porter@example.test", "table" ])
      expect(quantities(shared)).to eq([ 2 ])
    end

    it "only introduces a household's file that goes to the household collection", :aggregate_failures do
      as(sam)

      preview(file_with(household_profile("Elsewhere")))

      expect(shown).to include("This file holds a household collection, “Elsewhere”.")
      expect(shown).not_to include("Applying it replaces")

      apply
      expect(quantities(shared)).to eq([ 7 ])
      expect(Membership.find_by!(user: sam).household.name).to eq("Ada Lovelace's household")
    end

    it "keeps saying whose file it is when the apply answers with a fresh preview", :aggregate_failures do
      as(sam, household: false)
      preview(file_with(household_profile), household: false)
      fingerprint = html.at_css("input[name=fingerprint]")["value"]
      sam.account.lots.first.update!(quantity: 4)

      post collection_import_path, params: { fingerprint:, confirm_removal: "1", **drawn_for_own }

      expect(response).to have_http_status(:conflict)
      expect(shown).to include("This file holds a household collection, “Number Nine”.", "Applying it replaces your collection.")
    end
  end

  describe "the two forms of the profile (AC-7.4)" do
    before { as(ada, household: false) }

    def expect_refused(profile)
      preview(file_with(profile), household: false)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("This file isn&#39;t a well-formed export:")
    end

    it "refuses both kinds of field as not well-formed", :aggregate_failures do
      expect_refused(persons_profile.merge(household_profile))
      expect_refused(household_profile.merge("name" => "Grace Example"))
      expect_refused(household_profile.merge("email_address" => "grace@example.test"))
      expect_refused(household_profile.merge("collection_view" => "grid"))
    end

    it "refuses neither kind, and a blank household name", :aggregate_failures do
      expect_refused({})
      expect_refused(household_profile(" "))
      expect_refused("household_name" => nil)
    end

    # `household_name` is a field version 4 doesn't define, so a reader ignores it there.
    it "reads a file of an earlier version with a household_name beside the person's fields as a person's", :aggregate_failures do
      data = import_file_v4(ada, [ import_row(card, location: nil) ], profile: persons_profile(view: "table").merge(household_profile))

      preview(data, household: false)

      expect(response).to have_http_status(:ok)
      expect(shown).to include("The file's name is Grace Example.", "Your collection view would change to table.")
      expect(shown).not_to include("This file holds")
    end
  end
end

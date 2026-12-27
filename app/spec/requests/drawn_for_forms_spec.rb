require "rails_helper"

# Spec 123 decision 7 and AC-5.2: every form that writes on a page of a collection, and the export link, says which
# collection the page was drawn for. The crawl opens each such page over data of every kind and reads the HTML the app
# sends; its guard is that every write route of a checked controller is posted to by some form it found, so a new write
# form is either crawled or fails here.
RSpec.describe "The collection a page's forms carry", type: :request do
  include CollectionPagesHelpers

  # Routes the page's script sends, not a form: it takes its kind from the scanner's shell (spec/requests/scanner/drawn_for_spec.rb).
  def script_sent = %w[scanner/readings#create]

  def html = Nokogiri::HTML5(response.body)

  # The forms of the page that write; a sheet's `method="dialog"` closes it and sends nothing. The switch's form is left
  # out: its buttons post the kind to go to, so it carries none it was drawn for (spec/requests/collection_switch_spec.rb).
  def write_forms = html.css("form:not(.c-scope__form)").select { it["method"].to_s.downcase == "post" }

  def verb_of(form) = (form.at_css("input[name=_method]")&.[]("value") || form["method"]).downcase.to_sym

  def route_of(form)
    path = URI.parse(form["action"]).path
    Rails.application.routes.recognize_path(path, method: verb_of(form)).values_at(:controller, :action).join("#")
  end

  def kind_fields(form) = form.css("input[name=kind]").map { [ it["type"], it["value"] ] }

  def export_links = html.css("a[href^='#{collection_export_path}']").map { it["href"] }

  def expect_drawn_for(kind, page, found, stamp:)
    expect([ 200, 409, 422 ]).to include(response.status), "#{page} answered #{response.status}"
    write_forms.each do |form|
      expect(kind_fields(form)).to eq([ [ "hidden", kind ] ]), "#{page}: the form to #{form["action"]} carries #{kind_fields(form).inspect}"
      expect_stamped(page, form, stamp)
      found << route_of(form)
    end
    expect(export_links).to all(eq(collection_export_path(kind:))), "#{page}: the export links are #{export_links.inspect}"
  end

  # A form that moves something across also says which household it was drawn in (spec 139 decision 4).
  def expect_stamped(page, form, stamp)
    return unless crossing_write_routes.include?(route_of(form))

    stamps = form.css("input[type=hidden][name=household_stamp]").map { it["value"] }
    expect(stamps).to eq([ stamp ]), "#{page}: the form to #{form["action"]} carries the stamps #{stamps.inspect}"
  end

  # Opens every page of the collection +user+ works in and checks its forms and links.
  def expect_every_form_drawn_for(user, account)
    records = fill(account)
    work_in(user, records)
    found = []
    # A person with no household collection is drawn no form that needs a stamp.
    stamp = user.household_collection && Household::Crossing.stamp(user.household_collection)
    pages(records).each do |path|
      get path
      expect_drawn_for(account.kind, path, found, stamp:)
    end
    pages_after_a_write(user, records) { expect_drawn_for(account.kind, it, found, stamp:) }
    # A person households don't show for has no crossing page to crawl: the route is 404 to them (spec 139).
    missed = write_routes - found.uniq - script_sent - (crossings_show?(records) ? [] : crossing_write_routes) - other_loan_write_routes(records)
    expect(missed).to be_empty, "no crawled form posts to #{missed.join(", ")}"
  end

  describe "every write form of every collection page (AC-5.2)" do
    it "carries kind=personal for a person alone", :aggregate_failures do
      user = sign_in_as(create(:user))

      expect_every_form_drawn_for(user, user.account)
    end

    it "carries the working collection's kind in each collection of a household of two", :aggregate_failures do
      _owner, member = household_of_two
      sign_in_as(member)

      expect_every_form_drawn_for(member, member.account)
      use_household_collection(member)
      expect_every_form_drawn_for(member, household_collection_of(member))
    end

    it "carries it in each collection of a household of one that has a household collection", :aggregate_failures do
      owner, member = household_of_two
      member.destroy!
      sign_in_as(owner)

      expect_every_form_drawn_for(owner, owner.account)
      use_household_collection(owner)
      expect_every_form_drawn_for(owner, household_collection_of(owner))
    end

    it "carries it on the measurement page's sitting forms too", :aggregate_failures do
      corpus = Pathname(Dir.mktmpdir("corpus"))
      corpus.join("manifest.csv").write("file,set,number,foil\nIMG_1.jpeg,mom,123,no\n")
      Rails.configuration.x.scanner_measurement = { manifest: corpus.join("manifest.csv").to_s, dir: corpus.join("runs/live").to_s }
      user = sign_in_as(create(:user))
      work_in(user, fill(user.account))

      get scanner_measurement_path

      sitting = write_forms.select { route_of(it).start_with?("scanner/sittings") }
      expect(sitting).not_to be_empty
      sitting.each { expect(kind_fields(it)).to eq([ [ "hidden", "personal" ] ]) }
    ensure
      Rails.configuration.x.scanner_measurement = nil
      FileUtils.remove_entry(corpus)
    end
  end

  describe "the import preview, which a POST draws" do
    it "carries the collection in both collections, on the apply form and every export link", :aggregate_failures do
      _owner, member = household_of_two
      sign_in_as(member)

      [ member.account, household_collection_of(member) ].each do |account|
        create(:lot, account:, entry: printing("Gone Soon #{account.id}"))
        account.shared? ? use_household_collection(member) : use_own_collection(member)
        file = import_upload_file(import_file(member, [ import_row(printing("From The File #{account.id}")) ]))

        post collection_import_preview_path, params: { export_file: file, kind: account.kind }

        apply = write_forms.find { it["action"] == collection_import_path }
        expect(kind_fields(apply)).to eq([ [ "hidden", account.kind ] ])
        expect(html.at_css("main .c-import__note a")["href"]).to eq(collection_export_path(kind: account.kind))
        expect(export_links.size).to be >= 2
        expect(export_links).to all(eq(collection_export_path(kind: account.kind)))
      end
    end
  end

  describe "the pages that act on no collection" do
    let(:members) { household_of_two }
    let(:owner) { members.first }

    def expect_no_drawn_for(path, kind)
      expect(response.status).to eq(200), "#{path} answered #{response.status}"
      write_forms.each { expect(kind_fields(it)).to be_empty, "#{path}: the form to #{it["action"]} carries a kind" }
      expect(export_links).to all(eq(collection_export_path(kind:)))
    end

    it "carry no field, on the household page and the admin pages, while their export link still does", :aggregate_failures do
      owner.update!(admin: true)
      other = create(:user)
      sign_in_as(owner)
      use_household_collection(owner)

      [ household_path, edit_household_path, admin_users_path, new_admin_user_path, edit_admin_user_path(other), new_admin_user_deletion_path(other),
        admin_catalog_path, admin_price_refreshes_path, admin_jobs_path, licences_path ].each do |path|
        get path
        expect_no_drawn_for(path, "shared")
      end

      post household_invitation_path
      follow_redirect!
      expect(write_forms.map { route_of(it) }).to include("households/invitations#destroy")
      expect_no_drawn_for(household_path, "shared")
    end

    it "carry no field on the plan page, while its export link still does", :aggregate_failures, :hosted do
      owner.update!(admin: true)
      other = create(:user)
      sign_in_as(owner)
      use_household_collection(owner)

      get edit_admin_user_plan_path(other)

      expect(write_forms.map { route_of(it) }).to include("admin/users/plans#update")
      expect_no_drawn_for(edit_admin_user_plan_path(other), "shared")
    end

    it "carry none on the join's confirmation", :aggregate_failures do
      code = invitation_code_for(owner)
      sign_in_as(create(:user))

      post household_join_confirmation_path, params: { invitation_code: code }

      expect(write_forms.map { route_of(it) }).to include("households/memberships#create")
      expect_no_drawn_for("the confirmation", "personal")
    end
  end

  # The switch posts a kind as where to go, so its form gets no second one (spec 123 decision 7).
  it "adds no field to a form that posts to the switch", :aggregate_failures do
    controller = CurrenciesController.new
    controller.set_request!(ActionDispatch::TestRequest.create)
    Current.session = create(:user).sessions.create!
    view = controller.view_context

    switch = view.form_with(url: view.working_collection_path) { "" } + view.button_to("Switch", view.working_collection_path)
    other = view.button_to("Save", view.currency_path)

    expect(switch).not_to include('name="kind"')
    expect(other).to include('name="kind"')
  end

  it "no view calls collection_export_path but through the helper" do
    views = Rails.root.glob("app/views/**/*.erb").select { it.read.include?("collection_export_path") }

    expect(views).to eq([])
  end

  describe "a form submitted as drawn" do
    let(:member) { household_of_two.last }
    let(:shared) { household_collection_of(member) }

    before do
      sign_in_as(member)
      use_household_collection(member)
    end

    # What a browser sends for +form+ with the fields as drawn, +typed+ laid over them.
    def submit(form, typed)
      pairs = form.css("input[name], select[name], textarea[name]").reject { it["disabled"] }.filter_map do |field|
        case field.name
        when "select" then [ field["name"], (field.at_css("option[selected]") || field.at_css("option"))&.[]("value").to_s ]
        when "textarea" then [ field["name"], field.text ]
        else [ field["name"], field["value"].to_s ] unless %w[submit button file].include?(field["type"]) || (%w[checkbox radio].include?(field["type"]) && !field["checked"])
        end
      end
      post form["action"], params: Rack::Utils.parse_nested_query(URI.encode_www_form(pairs)).deep_merge(typed.deep_stringify_keys)
    end

    def form_to(path) = write_forms.find { it["action"] == path }

    it "adds a place to the household collection", :aggregate_failures do
      get locations_path

      submit(form_to(locations_path), location: { name: "Shelf" })

      expect(flash[:alert]).to be_nil
      expect(shared.locations.pluck(:name)).to eq([ "Shelf" ])
    end

    it "adds a lot to the household collection from a card page", :aggregate_failures do
      entry = printing("House Card")
      get new_catalog_entry_lot_path(entry)

      submit(form_to(catalog_entry_lots_path(entry)), lot: { quantity: "2" })

      expect(flash[:alert]).to be_nil
      expect(shared.lots.pluck(:catalog_entry_id, :quantity)).to eq([ [ entry.id, 2 ] ])
      expect(member.account.lots).to be_empty
    end

    it "changes the household collection's currency", :aggregate_failures do
      get edit_currency_path

      submit(form_to(currency_path), account: { currency: "EUR" })

      expect(flash[:alert]).to be_nil
      expect(shared.reload.currency).to eq("EUR")
      expect(member.account.reload.currency).to eq("USD")
    end
  end
end

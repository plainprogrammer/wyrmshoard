require "rails_helper"

# Spec 123 decision 9 (its Q6 is pending): the number-entry list, the scanner sitting with its place and condition and the
# stored import upload are one per member and collection, though the household collection is one account for all of them
# (AC-3.3, AC-3.6, AC-3.7).
RSpec.describe "Working state per member and collection", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let!(:sam) { join_household(create(:user, name: "Sam"), of: ada) }
  let!(:bolt) { printing("1", "Lightning Bolt") }
  let!(:opt) { printing("2", "Opt") }

  def shared = @shared ||= household_collection_of(ada)
  def mh3 = @mh3 ||= create(:catalog_set, code: "mh3", name: "Modern Horizons 3")
  def stream = { "Accept" => "text/vnd.turbo-stream.html, text/html" }

  def printing(number, name)
    entry = create(:catalog_entry, set: mh3, number:, language: "en", name:, identity: create(:catalog_identity, name:))
    create(:mtg_printing, entry:, finishes: %w[nonfoil foil])
    entry
  end

  # Signs in as +user+, working in the household collection unless +household+ is false.
  def as(user, household: true)
    delete session_path
    sign_in_as(user)
    household ? use_household_collection(user) : use_own_collection(user)
  end

  def kind(household) = household ? drawn_for_household : drawn_for_own
  def html = Nokogiri::HTML5(response.body)

  def add_by_number(number, household: true)
    post collection_number_entry_lines_path, params: { type: "mtg", set: "mh3", language: "en",
      line: { number:, quantity: "1", finish: "nonfoil", line_key: SecureRandom.hex(16) }, **kind(household) }
  end

  def scan(card, household: true)
    post scanner_sitting_entries_path, headers: stream,
      params: { entry: { printing: card.external_key, finish: "nonfoil", reading_key: SecureRandom.hex(16) }, **kind(household) }
  end

  def set_condition(value) = patch(scanner_sitting_path, params: { sitting: { condition: value }, **drawn_for_household }, headers: stream)

  def preview(card, by:, quantity: 1)
    post collection_import_preview_path,
      params: { export_file: import_upload_file(import_file(by, [ import_row(card, quantity:) ])), **drawn_for_household }
    expect(response).to have_http_status(:ok)
  end

  # What one member's page says their list holds.
  def listed_names
    get collection_number_entry_path(type: "mtg", set: "mh3", language: "en")
    html.css("main li").filter_map { |item| [ "Lightning Bolt", "Opt" ].find { item.text.include?(it) } }.uniq
  end

  def scanned_rows
    get scanner_path
    html.css("#scanner_sitting li").map { it.text.squish }
  end

  def working_state(account, member)
    [ account.number_entry(member)&.lines&.order(:id)&.map(&:attributes),
      account.scanner_sitting(member)&.then { [ it.attributes, it.entries.order(:id).map(&:attributes) ] },
      account.import_upload(member)&.attributes ]
  end

  def disk_path(blob)
    token = ActiveStorage.verifier.generate({ key: blob.key, content_type: blob.content_type, disposition: "attachment",
      service_name: blob.service_name }, expires_in: 5.minutes, purpose: :blob_key)
    rails_disk_service_path(token, filename: blob.filename)
  end

  describe "two members in the household collection (AC-3.6)" do
    before do
      as(ada)
      add_by_number("1")
      set_condition("near_mint")
      scan(bolt)
      preview(bolt, by: ada, quantity: 7)
    end

    let!(:adas) { working_state(shared, ada) }

    it "shows each member only their own list, sitting and preview, and every card added is the household's", :aggregate_failures do
      as(sam)
      expect(listed_names).to eq([])
      expect(scanned_rows).to eq([])

      add_by_number("2")
      scan(opt)
      preview(opt, by: sam, quantity: 3)

      expect(listed_names).to eq([ "Opt" ])
      expect(scanned_rows).to contain_exactly(a_string_including("Opt"))
      expect(shared.number_entry(sam).lines.sole.entry).to eq(opt)
      expect(shared.scanner_sitting(sam).entries.sole.printing).to eq(opt)
      expect(shared.import_upload(sam)).not_to eq(shared.import_upload(ada))
      expect(working_state(shared, ada)).to eq(adas)
      expect([ ada.account.lots.count, sam.account.lots.count ]).to eq([ 0, 0 ])
      expect(shared.lots.sum(:quantity)).to eq(4) # two adds each
    end

    it "changes nothing of the other's when one sets a place and condition, then ends their sitting", :aggregate_failures do
      place = create(:location, account: shared)
      as(sam)
      patch scanner_sitting_path, headers: stream, params: { sitting: { condition: "damaged", location_id: place.id }, **drawn_for_household }
      expect(shared.scanner_sitting(sam)).to have_attributes(condition: "damaged", location: place)
      expect(working_state(shared, ada)).to eq(adas)

      post scanner_sitting_ending_path, params: drawn_for_household
      post collection_number_entry_ending_path, params: drawn_for_household

      expect(shared.scanner_sitting(sam)).to be_nil
      expect(working_state(shared, ada)).to eq(adas)
    end

    def sent_for_the_other
      line = shared.number_entry(ada).lines.sole
      entry = shared.scanner_sitting(ada).entries.sole
      blob = shared.import_upload(ada).file.blob
      [ -> { post collection_number_entry_line_undo_path(line), params: drawn_for_household },
        -> { post scanner_sitting_entry_undo_path(entry), headers: stream, params: drawn_for_household },
        -> { get rails_blob_path(blob) }, -> { get disk_path(blob) } ]
    end

    it "answers 404 to the other's line, sitting entry and stored file, and changes nothing", :aggregate_failures do
      requests = sent_for_the_other
      as(sam)
      add_by_number("2") # a list and a sitting of his own, so a miss isn't for want of one
      scan(opt)
      lots = -> { shared.lots.order(:id).map(&:attributes) }
      before = lots.call

      requests.each_with_index do |request, index|
        instance_exec(&request)
        expect(response).to have_http_status(:not_found), "request #{index}"
      end

      expect(lots.call).to eq(before)
      expect(working_state(shared, ada)).to eq(adas)
    end

    it "serves each member their own stored file", :aggregate_failures do
      get disk_path(shared.import_upload(ada).file.blob)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("collector-export")
    end

    # The apply names no upload: it reads the requester's own, so another's fingerprint finds nothing of theirs.
    it "never applies the other's preview", :aggregate_failures do
      fingerprint = shared.import_upload(ada).fingerprint
      lots = shared.lots.order(:id).map(&:attributes)
      as(sam)

      post collection_import_path, params: { fingerprint:, confirm_removal: "1", **drawn_for_household }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(Collections::ImportsController::PREVIEW_AGAIN)

      preview(opt, by: sam)
      post collection_import_path, params: { fingerprint:, confirm_removal: "1", **drawn_for_household }

      expect(response).to have_http_status(:conflict) # about his own file
      expect(shared.lots.order(:id).map(&:attributes)).to eq(lots)
      expect(working_state(shared, ada)).to eq(adas)
    end

    it "ends every member's list and sitting of that collection on an apply, and no other's (decision 9)", :aggregate_failures do
      as(sam, household: false)
      add_by_number("1", household: false)
      scan(bolt, household: false)
      own = working_state(sam.account, sam)
      as(sam)
      add_by_number("2")
      scan(opt)
      preview(opt, by: sam, quantity: 5)

      post collection_import_path, params: { fingerprint: shared.import_upload(sam).fingerprint, confirm_removal: "1", **drawn_for_household }

      expect(response).to redirect_to(collection_path)
      expect([ NumberEntry, Scanner::Sitting ].map { it.where(account_id: shared.id).count }).to eq([ 0, 0 ])
      expect(shared.import_upload(sam)).to be_nil
      expect(shared.import_upload(ada)).to be_present # her preview is hers; applying it will say what changed
      expect(working_state(sam.account, sam)).to eq(own)
    end
  end

  describe "switching (AC-3.3)" do
    it "shows the member's working state of the collection they are in", :aggregate_failures do
      as(ada, household: false)
      add_by_number("1", household: false)
      scan(bolt, household: false)
      own = working_state(ada.account, ada)

      use_household_collection(ada)
      expect(listed_names).to eq([])
      expect(scanned_rows).to eq([])
      add_by_number("2")
      scan(opt)
      expect(listed_names).to eq([ "Opt" ])

      use_own_collection(ada)
      expect(listed_names).to eq([ "Lightning Bolt" ])
      expect(scanned_rows).to contain_exactly(a_string_including("Lightning Bolt"))
      expect(working_state(ada.account, ada)).to eq(own)
    end
  end

  describe "deleting a member (AC-3.7)" do
    let(:admin) { create(:admin) }

    def fill(account, member)
      NumberEntry.add!(account:, user: member, entry: bolt, quantity: 1, finish: "nonfoil", line_key: SecureRandom.hex(16))
      Scanner::Sitting.add!(account:, user: member, printing: bolt, finish: "nonfoil", reading_key: SecureRandom.hex(16))
      ImportUpload.store!(account:, user: member, bytes: "{}", plan: ImportHelpers::FakePlan.new("fp"))
    end

    def rows_of(member) = [ NumberEntry, Scanner::Sitting, ImportUpload ].map { it.where(user_id: member.id).count }
    def kept?(blob) = [ ActiveStorage::Blob.exists?(blob.id), blob.service.exist?(blob.key) ]

    it "removes their working state and stored file from every collection, and leaves the other's", :aggregate_failures do
      [ ada, sam ].each { fill(shared, it) }
      fill(sam.account, sam)
      blobs = ImportUpload.where(user_id: sam.id).map { it.file.blob }
      adas = working_state(shared, ada)

      sign_in_as(admin)
      delete admin_user_path(sam)

      expect([ flash[:alert], User.exists?(sam.id), rows_of(sam) ]).to eq([ nil, false, [ 0, 0, 0 ] ])
      expect(blobs.map { kept?(it) }).to eq([ [ false, false ] ] * 2)
      expect(working_state(shared, ada)).to eq(adas)
      expect(kept?(shared.import_upload(ada).file.blob)).to eq([ true, true ])
    end

    # A departure removes it; a request still running when the removal commits can leave some behind.
    it "removes what a departed member has in the household collection when they are deleted", :aggregate_failures do
      shared
      Household::Leaving.new(user: ada).remove!(sam.id)
      fill(shared, sam)

      User.find(sam.id).destroy!

      expect(rows_of(sam)).to eq([ 0, 0, 0 ])
    end
  end
end

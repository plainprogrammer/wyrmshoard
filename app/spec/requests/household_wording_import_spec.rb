require "rails_helper"

# Spec 127 Stories 1 and 2 for import, its preview and the currency: in the household collection they name it, in the
# words of spec 123 decision 14, and the two result lines spec 127 decision 3 words its own way. The own collection's
# sentences are pinned by the import and currency specs.
RSpec.describe "The household collection's words on import and currency", type: :request do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let!(:card) { import_printing(name: "House Card") }

  def html = Nokogiri::HTML5(response.body)
  def text(selector) = html.css(selector).map { it.text.squish }

  def work_in_the_household_collection
    sign_in_as(member)
    use_household_collection(member)
  end

  def preview(data, kind: drawn_for_household)
    post collection_import_preview_path, params: { export_file: import_upload_file(data), **kind }
  end

  def apply(fingerprint, kind: drawn_for_household)
    post collection_import_path, params: { fingerprint:, confirm_removal: "1", **kind }
  end

  def fingerprint = html.at_css("input[name=fingerprint]")["value"]
  def one_lot(**fields) = import_file(member, [ import_row(card, quantity: 3) ], **fields)

  def status_lines = text(".c-import > .c-status__message")
  def apply_note = text(".c-import .c-form .c-import__note").first
  def back_links = text(".c-form__actions a[href='#{collection_path}']")

  describe "the import page and its previews (AC-1.7)" do
    before { work_in_the_household_collection }

    it "names the household on the import page and before an apply that only adds", :aggregate_failures do
      get new_collection_import_preview_path

      expect(text("#export_file_hint")).to eq([ "A .json file from Export collection, at most 32 MB. " \
        "Previewing shows what importing it would do and changes nothing in the household collection." ])

      preview(one_lot)

      expect(status_lines.first).to eq("This file can be applied. Previewing changed nothing in the household collection.")
      expect(apply_note).to eq("Applying can't be undone. Download the household collection as it is now first.")
      expect(back_links).to eq([ "Back to the household collection" ])
    end

    it "names the household for a person's file older than each part, which removes lots", :aggregate_failures do
      create(:lot, account: shared, entry: card, location: create(:deck, account: shared).zone("main"), quantity: 1, finish: "foil")

      preview(one_lot(currency: "EUR"))

      expect(text(".c-import > .c-import__note")).to include("This file holds a person's collection. Applying it replaces the household collection.")
      expect(apply_note).to eq("Applying removes 1 lot (1 copy) and can't be undone. Download the household collection as it is now first.")
      expect(text("#profile_notes li")).to include("The household collection's prices would be shown in EUR instead of USD. Nothing is converted.")
      expect(text("#locations_stay")).to eq([ "This file was written before locations existed, so the household collection's locations would stay as they are." ])
      expect(text("#decks_stay")).to eq([ "This file was written before decks existed, so the household collection's decks would stay, " \
        "but the copies in them (1 lot) would be removed. This file was written before proxies existed, so the household collection's proxies would stay." ])
      expect(text("#wishes_note")).to eq([ "This file was written before wishes were part of an export, so the household collection's wishes would stay." ])
    end

    it "names the household when the file has nothing to change or has problem rows", :aggregate_failures do
      preview(import_file(member, []))

      expect(status_lines).to include("This file has nothing to change: the household collection already holds what it describes.")
      expect(text("#decks_stay").sole).to start_with("This file was written before decks existed, so the household collection's decks would stay.")

      preview(import_file(member, [ import_row(card, finish: "etched") ]))

      expect(status_lines.first).to eq("This file can't be applied: 1 row has problems. Previewing changed nothing in the household collection.")
      expect(back_links).to eq([ "Back to the household collection" ])
    end

    it "names the household when a deck's name is taken", :aggregate_failures do
      create(:deck, account: shared, name: "Burn")

      preview(import_file_v3(member, [], locations: [ "Burn" ]))

      expect(response).to have_http_status(:unprocessable_content)
      expect(text("#export_file_error")).to eq([ "A deck in the household collection is called “Burn”, like a place in this file. " \
        "Rename one of them and preview again." ])
    end

    it "names the household when places and decks together are too many", :aggregate_failures do
      create(:deck, account: shared, name: "Burn")

      preview(import_file_v2(member, [], locations: Array.new(Location::MAX_PER_ACCOUNT) { "Box #{it}" }))

      expect(response).to have_http_status(:unprocessable_content)
      expect(text("#export_file_error")).to eq([ "This file and the household collection's decks together would have more than 500 locations." ])
    end
  end

  it "keeps the own words for a household's file previewed in the own collection (AC-3.1)", :aggregate_failures do
    sign_in_as(member)
    create(:lot, account: member.account, entry: card, quantity: 1, finish: "foil")
    data = import_file_v5(member, [ import_row(card, quantity: 3, location: nil) ], profile: { "household_name" => "Number Nine" }, currency: "EUR")

    preview(data, kind: drawn_for_own)

    expect(status_lines.first).to eq("This file can be applied. Previewing changed nothing in your collection.")
    expect(apply_note).to eq("Applying removes 1 lot (1 copy) and can't be undone. Download your current collection first.")
    expect(text("#profile_notes li")).to include("Your prices would be shown in EUR instead of USD. Nothing is converted.")
    expect(back_links).to eq([ "Back to your collection" ])
  end

  describe "an apply (AC-2.1)" do
    it "names the household when it fails and when it succeeds", :aggregate_failures do
      work_in_the_household_collection
      preview(one_lot(currency: "EUR"))
      shown = fingerprint
      allow(CollectionImport::WorkingState).to receive(:clear!).and_raise(RuntimeError, "disk full")

      apply(shown)

      expect(response).to have_http_status(:internal_server_error)
      expect(text(".c-status__message--alert")).to eq([ "Nothing was changed. The household collection is as it was, " \
        "and the preview is still kept, so you can try again." ])
      expect(back_links).to eq([ "Back to the household collection" ])

      allow(CollectionImport::WorkingState).to receive(:clear!).and_call_original
      apply(shown)

      expect(flash[:notice]).to eq("Imported into the household collection: 1 lot added, 0 changed, 0 removed; prices now shown in EUR")
    end

    it "keeps the own line in the own collection", :aggregate_failures do
      sign_in_as(member)
      preview(one_lot, kind: drawn_for_own)

      apply(fingerprint, kind: drawn_for_own)

      expect(flash[:notice]).to eq("Imported: 1 lot added, 0 changed, 0 removed")
    end
  end

  it "names the household on the currency page and its result (AC-1.7, AC-2.1)", :aggregate_failures do
    work_in_the_household_collection
    get edit_currency_path

    expect(text("#account_currency-hint")).to eq([ "Changing the currency doesn't convert the prices entered in the household collection. " \
      "They keep their amounts and are shown in the currency you choose." ])

    patch currency_path, params: { account: { currency: "EUR" }, **drawn_for_household }

    expect(flash[:notice]).to eq("Prices in the household collection are now shown in EUR.")
  end
end

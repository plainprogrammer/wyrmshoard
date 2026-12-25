require "rails_helper"

# Spec 142 AC-7.4 to AC-7.6: what the import's pages say about borrowed copies.
RSpec.describe "Import and borrowed copies", type: :request do
  let(:member) { household_of_two.last }
  let(:own) { member.account }
  let(:shared) { household_collection_of(member) }
  let(:card) { import_printing(name: "Sol Ring") }

  before { sign_in_as(member) }

  def html = Nokogiri::HTML5(response.body)
  def shown = html.at_css("main").text.squish
  def error = html.at_css("#export_file_error")&.text&.squish
  def borrowed_row(from = nil) = import_row(card, location: { "borrowed_by" => "Sam", "from" => from })
  def lots_file(*lots, **) = import_file_v5(member, lots, **)

  def preview(data, kind) = post(collection_import_preview_path, params: { export_file: import_upload_file(data), **kind })

  def apply(kind)
    fingerprint = ImportUpload.sole.fingerprint
    post collection_import_path, params: { fingerprint:, confirm_removal: "1", **kind }
  end

  def lend(quantity = 1, **attributes)
    create(:loan, member:, **attributes).tap { create(:lot, account: shared, entry: card, location: it.location, quantity:) }
  end

  def state = [ Lot.order(:id).pluck(:id, :location_id, :quantity), Loan.order(:id).pluck(:id, :zone_id), Deck.order(:id).pluck(:location_id, :format) ]

  describe "in a collection of one's own (AC-7.4)" do
    let(:message) { "This file has borrowed copies, which only a household collection can hold." }

    before { use_own_collection(member) }

    it "refuses the preview, keeping no upload", :aggregate_failures do
      preview(lots_file(borrowed_row), drawn_for_own)

      expect(response).to have_http_status(:unprocessable_content)
      expect(error).to eq(message)
      expect(ImportUpload.count).to eq(0)
    end

    it "refuses an apply and changes nothing", :aggregate_failures do
      create(:lot, account: own, entry: card)
      store_import!(account: own, data: lots_file(borrowed_row), forced: true)
      before = state

      apply(drawn_for_own)

      expect(response).to have_http_status(:unprocessable_content)
      expect(error).to eq(message)
      expect(state).to eq(before)
    end

    it "names the deck an apply would remove while it borrows (AC-7.6)", :aggregate_failures do
      deck = create(:deck, account: own, name: "Izzet Tempo")
      lend(zone: deck.zone("main"))
      preview(lots_file, drawn_for_own)
      expect(response).to have_http_status(:ok)
      before = state

      apply(drawn_for_own)

      expect(response).to have_http_status(:unprocessable_content)
      expect(error).to eq("The deck “Izzet Tempo” holds borrowed copies. Return them to the household before applying this file.")
      expect(state).to eq(before)
    end
  end

  describe "in the household collection" do
    before { use_household_collection(member) }

    it "refuses the preview with the count, keeping no upload (AC-7.5)", :aggregate_failures do
      lend(2)

      preview(lots_file(import_row(card, location: nil)), drawn_for_household)

      expect(response).to have_http_status(:unprocessable_content)
      expect(error).to eq("2 copies are borrowed. Mark them returned before applying a file.")
      expect(ImportUpload.count).to eq(0)
    end

    it "refuses an apply of a file previewed before the borrow (AC-7.5)", :aggregate_failures do
      preview(lots_file(import_row(card, location: nil)), drawn_for_household)
      lend
      before = state

      apply(drawn_for_household)

      expect(response).to have_http_status(:unprocessable_content)
      expect(error).to eq("1 copy is borrowed. Mark it returned before applying a file.")
      expect(state).to eq(before)
    end

    it "writes a borrowed row with a problem as borrowed by its borrower, in no place of the household's", :aggregate_failures do
      preview(lots_file(borrowed_row("Long box")), drawn_for_household)

      expect(shown).to include("Borrowed by Sam", "Its source “Long box” isn't one of the file's locations.")
      expect(shown).not_to include("in Borrowed by")
    end
  end
end

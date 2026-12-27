require "rails_helper"

# Spec 163: a sitting's language, as "Set" stores it and the scanner page says it (decisions 4 to 8).
RSpec.describe "A scanner sitting's language", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:stream) { { "Accept" => "text/vnd.turbo-stream.html, text/html" } }
  let(:unknown) { "That language isn't in this catalog. Choose again." }

  before { sign_in_as(user) }

  def html = Nokogiri::HTML5(response.body)
  def holds(languages, finished_at: 1.hour.ago) = create(:catalog_refresh_run, languages:, finished_at:)
  def set(shown: nil, **fields) = patch(scanner_sitting_path, params: { sitting: fields, shown: }.compact, headers: stream)
  def choose(**choices) = Scanner::Sitting.choose!(account:, **choices)
  def picker = html.at_css("#scanner_picker form[action='#{scanner_sitting_path}']")
  def field = picker.at_css("select#sitting_language")
  def options = field.css("option").map { [ it.text, it["value"] ] }
  def chosen = field.at_css("option[selected]").text
  def said = html.at_css("turbo-stream[target=scanner_destination_status] .c-status__message").text.squish
  def emptied(target) = html.at_css("turbo-stream[action=update][target=#{target}] template")&.inner_html&.strip
  def bar = html.at_css("#scanner_sitting_bar")

  context "with a catalog holding English, German and Japanese" do
    before { holds("en,de,ja") }

    it "shows the field after Location (AC-1.1)", :aggregate_failures do
      create(:location, account:, name: "Blue binder")
      get scanner_path
      expect(picker["id"]).to eq("scanner_sitting_form")
      expect(picker.css("select").map { it["id"] }).to eq(%w[sitting_condition sitting_location_id sitting_language])
      expect(picker.at_css("label[for=sitting_language]").text).to eq("Language")
      expect(options).to eq([ [ "Not set", "" ], [ "English", "en" ], [ "German", "de" ], [ "Japanese", "ja" ] ])
      expect(chosen).to eq("Not set")
    end

    it "opens a sitting in Japanese and keeps showing it (AC-1.2, AC-1.3)", :aggregate_failures do
      create(:location, account:, name: "Blue binder")
      set(language: "ja")
      expect(response).to have_http_status(:ok)
      expect(said).to eq("Cards you scan now: condition not specified, Japanese, no location.")
      expect(account.scanner_sitting).to have_attributes(language: "ja", condition: nil, location: nil)
      expect(chosen).to eq("Japanese")
      get scanner_path
      expect(chosen).to eq("Japanese")
    end

    it "says nothing about a language not set", :aggregate_failures do
      set(condition: "near_mint", language: "")
      expect(said).to eq("Cards you scan now: Near mint.")
      expect(account.scanner_sitting.language).to be_nil
    end

    it "refuses an unknown or unheld language, writing nothing (AC-1.6)", :aggregate_failures do
      %w[xx fr].each do |value|
        set(condition: "near_mint", language: value)
        expect(response).to have_http_status(:unprocessable_content), value
        expect(said).to eq(unknown)
        expect(chosen).to eq("Not set")
      end
      expect(Scanner::Sitting.count).to eq(0)
    end

    it "says the condition's message first, then the location's (AC-1.6)", :aggregate_failures do
      set(condition: "nope", language: "xx")
      expect(said).to eq(Scanner::SittingsController::UNKNOWN_CONDITION)
      set(location_id: "999999", language: "xx")
      expect(said).to eq(Scanner::SittingsController::GONE)
      expect(Scanner::Sitting.count).to eq(0)
    end

    it "clears the only choice, leaving no sitting (AC-1.4)", :aggregate_failures do
      choose(language: "ja")
      set(language: "")
      expect(response).to have_http_status(:ok)
      expect(Scanner::Sitting.count).to eq(0)
      expect(bar.at_css(".c-scan__dest-lang")).to be_nil
      expect(bar.at_css(".c-scan__done")).to be_nil
      expect(said).to eq("Cards you scan now: condition not specified.")
    end

    it "answers 400 with none of the three keys", :aggregate_failures do
      set(other: "1")
      expect(response).to have_http_status(:bad_request)
      expect(Scanner::Sitting.count).to eq(0)
    end

    it "drops a shown result when the language changes (AC-3.3)", :aggregate_failures do
      choose(language: "ja")
      set(language: "en", shown: "1")
      expect([ emptied("scanner_result"), emptied("status") ]).to eq([ "", "" ])
      expect(said).to eq("Cards you scan now: condition not specified, English. Scan the card again.")
    end

    it "drops a shown result when the language is cleared, the sitting going with it (AC-3.3)", :aggregate_failures do
      choose(language: "ja")
      set(language: "", shown: "1")
      expect([ emptied("scanner_result"), emptied("status") ]).to eq([ "", "" ])
      expect(said).to eq("Cards you scan now: condition not specified. Scan the card again.")
    end

    it "keeps the result when the language does not change (AC-3.4)", :aggregate_failures do
      choose(language: "ja")
      set(condition: "near_mint", language: "ja", shown: "1")
      expect(response).to have_http_status(:ok)
      expect([ emptied("scanner_result"), emptied("status") ]).to eq([ nil, nil ])
      expect(said).to eq("Cards you scan now: Near mint, Japanese.")
    end

    it "says nothing about scanning again with no result shown (AC-1.2)", :aggregate_failures do
      choose(language: "ja")
      set(language: "en")
      expect([ emptied("scanner_result"), emptied("status") ]).to eq([ nil, nil ])
      expect(said).to eq("Cards you scan now: condition not specified, English.")
    end

    it "refuses a form drawn for the other collection, writing nothing", :aggregate_failures do
      join_household(create(:user), of: user)
      use_household_collection(user)
      patch scanner_sitting_path, params: { **drawn_for_own, sitting: { language: "ja" }, shown: "1" }, headers: stream
      expect(response).to have_http_status(:unprocessable_content)
      expect(html.css("turbo-stream").map { it["target"] }).to eq([ "scanner_destination_status" ])
      expect(Scanner::Sitting.count).to eq(0)
    end
  end

  context "with nothing to choose (AC-4.1)" do
    it "has no field with one held language and none set", :aggregate_failures do
      holds("en")
      get scanner_path
      expect(picker.at_css("select#sitting_condition")).not_to be_nil
      expect(field).to be_nil
    end

    it "has no field with no applied refresh" do
      get scanner_path
      expect(field).to be_nil
    end
  end

  context "when the catalog dropped the sitting's language" do
    before do
      holds("en,ja", finished_at: 2.hours.ago)
      choose(language: "ja")
      holds("en")
    end

    it "shows it as not in the catalog (AC-4.2)", :aggregate_failures do
      get scanner_path
      expect(chosen).to eq("Japanese (not in the catalog)")
      expect(options).to eq([ [ "Not set", "" ], [ "English", "en" ], [ "Japanese (not in the catalog)", "ja" ] ])
    end

    it "accepts the sitting's dropped language sent back (AC-4.3)", :aggregate_failures do
      set(condition: "near_mint", language: "ja")
      expect(response).to have_http_status(:ok)
      expect(account.scanner_sitting).to have_attributes(condition: "near_mint", language: "ja")
    end

    it "takes Not set, and the field goes (AC-4.5)", :aggregate_failures do
      set(language: "")
      expect(response).to have_http_status(:ok)
      expect(Scanner::Sitting.count).to eq(0)
      expect(field).to be_nil
    end
  end
end

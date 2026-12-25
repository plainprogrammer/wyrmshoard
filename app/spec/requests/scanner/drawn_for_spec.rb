require "rails_helper"

# Spec 123 decision 7 and AC-5.4: a scanner page drawn in one collection, sent from a session that now works in the other,
# writes nothing, and each request is answered in its own place (spec, "The scanner's refusals").
RSpec.describe "A scanner request drawn for the other collection", type: :request do
  let(:member) { household_of_two.last }
  let(:identity) { create(:catalog_identity, name: "Lightning Bolt") }
  let!(:printing) do
    create(:mtg_printing, finishes: %w[nonfoil foil],
      entry: create(:catalog_entry, identity:, name: "Lightning Bolt", set: create(:catalog_set, code: "mom"), number: "123")).entry
  end

  def shared = household_collection_of(member)

  def key = "a" * 32

  def turbo = { "Accept" => "text/vnd.turbo-stream.html, text/html" }

  def for_your_own = "Nothing was changed. This page was for your collection, and you're now in the household collection."
  def for_the_household = "Nothing was changed. This page was for the household collection, and you're now in your collection."
  def reload_the_page = "Nothing was changed. Reload the page and try again."

  # Everything the scanner writes, so that "nothing was changed" is read from the rows.
  def everything = [ Lot, Scanner::Sitting, Scanner::SittingEntry, BulkRemoval ].map { |model| model.order(:id).map(&:attributes) }

  # Runs the block, which sends requests, and checks that they changed no row.
  def expect_nothing_written
    before = everything
    yield
    expect(everything).to eq(before)
  end

  # An add already in the sitting of +account+, so that there is something a stale request could undo or end.
  def add_in(account, reading_key:) = Scanner::Sitting.add!(account:, user: member, printing:, finish: "foil", reading_key:).entry

  def streams = Nokogiri::HTML5(response.body).css("turbo-stream").map { it["target"] }

  def said_in(target) = Nokogiri::HTML5(response.body).at_css("turbo-stream[target=#{target}] template").text.strip

  before do
    Catalog::NameIndex.new("mtg").rebuild
    sign_in_as(member)
  end

  describe "from a page of the own collection, the session now in the household's" do
    let!(:own_entry) { add_in(member.account, reading_key: "b" * 32) }

    before do
      add_in(shared, reading_key: "c" * 32)
      use_household_collection(member)
    end

    it "a card's reading: 422, the sentence in the pane's status region, no result", :aggregate_failures do
      expect_nothing_written do
        post scanner_readings_path, params: { **drawn_for_own, reading: { name_text: "Lightning Bolt", collector_text: "R 0123\nMOM • EN", key: } }, headers: turbo

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(streams).to eq([ "status" ])
        expect(said_in("status")).to eq(for_your_own)
      end
    end

    it "\"All printings\" and \"Show 20 more\": 200, the selection frame holding the sentence and no add button", :aggregate_failures do
      expect_nothing_written do
        [ {}, { limit: 40 } ].each do |more|
          get scanner_printings_path(card: identity.external_key, key:, match: printing.external_key, **drawn_for_own, **more),
            headers: { "Turbo-Frame" => "scanner_selection" }

          expect(response).to have_http_status(:ok)
          frame = Nokogiri::HTML5(response.body).at_css("turbo-frame#scanner_selection")
          expect(frame.text.strip).to eq(for_your_own)
          expect(frame.at_css("[role=alert] .c-status__message--alert")).to be_present
          expect(frame.css("form, button, a, .c-scanpane__add, .c-scanpane__card")).to be_empty
        end
      end
    end

    it "add a card: 422 to the pane's status region", :aggregate_failures do
      expect_nothing_written do
        post scanner_sitting_entries_path, params: { **drawn_for_own, entry: { printing: printing.external_key, finish: "foil", reading_key: key } }, headers: turbo

        expect(response).to have_http_status(:unprocessable_content)
        expect(streams).to eq([ "status" ])
        expect(said_in("status")).to eq(for_your_own)
      end
    end

    it "set the destination: 422 to the destination sheet's status, and nothing is redrawn", :aggregate_failures do
      expect_nothing_written do
        patch scanner_sitting_path, params: { **drawn_for_own, sitting: { condition: "lightly_played" } }, headers: turbo

        expect(response).to have_http_status(:unprocessable_content)
        expect(streams).to eq([ "scanner_destination_status" ])
        expect(said_in("scanner_destination_status")).to eq(for_your_own)
      end
    end

    it "undo an add: 422 to the list's status and the after-add line, which loses its Undo", :aggregate_failures do
      expect_nothing_written do
        post scanner_sitting_entry_undo_path(own_entry), params: drawn_for_own, headers: turbo

        expect(response).to have_http_status(:unprocessable_content)
        expect(streams).to eq([ "scanner_list_status", "scanner_added_text", "scanner_added_action" ])
        expect([ said_in("scanner_list_status"), said_in("scanner_added_text") ]).to eq([ for_your_own, for_your_own ])
        expect(Nokogiri::HTML5(response.body).at_css("turbo-stream[target=scanner_added_action]").css("form, button, a")).to be_empty
      end
    end

    it "end the sitting: 303 to the scanner, the alert on the after-add line", :aggregate_failures do
      expect_nothing_written do
        post scanner_sitting_ending_path, params: drawn_for_own

        expect(response).to redirect_to(scanner_path)
        expect(response).to have_http_status(:see_other)
        expect(flash[:alert]).to eq(for_your_own)

        follow_redirect!
        line = Nokogiri::HTML5(response.body).at_css(".c-scan__line--added")
        expect(line["class"]).to include("c-scan__line--alert")
        expect(line.at_css("#scanner_added_text").text).to eq(for_your_own)
      end
    end
  end

  it "answers the same from a page of the household collection, the session now in the own", :aggregate_failures do
    entry = add_in(shared, reading_key: "c" * 32)
    before = everything

    post scanner_sitting_entry_undo_path(entry), params: drawn_for_household, headers: turbo
    expect(said_in("scanner_list_status")).to eq(for_the_household)

    post scanner_sitting_entries_path, params: { **drawn_for_household, entry: { printing: printing.external_key, finish: "foil", reading_key: key } }, headers: turbo
    expect(said_in("status")).to eq(for_the_household)
    expect(everything).to eq(before)
  end

  it "refuses a request that names no collection once households show, each in its place", :aggregate_failures do
    before = everything

    post scanner_sitting_entries_path, params: { entry: { printing: printing.external_key, finish: "foil", reading_key: key } }, headers: turbo
    expect(said_in("status")).to eq(reload_the_page)

    get scanner_printings_path(card: identity.external_key, key:), headers: { "Turbo-Frame" => "scanner_selection" }
    expect(Nokogiri::HTML5(response.body).at_css("turbo-frame#scanner_selection").text.strip).to eq(reload_the_page)
    expect(everything).to eq(before)
  end

  describe "a scanner page's requests carry its collection" do
    def html = Nokogiri::HTML5(response.body)

    def kinds(links) = links.map { Rack::Utils.parse_query(URI.parse(it["href"]).query)["kind"] }

    it "on the reading's value and on every form of the page", :aggregate_failures do
      %w[personal shared].each do |kind|
        kind == "shared" ? use_household_collection(member) : use_own_collection(member)
        add_in(kind == "shared" ? shared : member.account, reading_key: SecureRandom.hex(16))

        get scanner_path

        expect(html.at_css(".c-scan")["data-card-reader-kind-value"]).to eq(kind)
        forms = html.css("main.c-scan form").reject { it["method"] == "dialog" }
        expect(forms).not_to be_empty
        forms.each { expect(it.css("input[name=kind]").map { |field| field["value"] }).to eq([ kind ]) }
      end
    end

    it "on a reading's \"All printings\" and \"Show 20 more\" links", :aggregate_failures do
      use_household_collection(member)
      21.times { |i| create(:mtg_printing, entry: create(:catalog_entry, identity:, name: "Lightning Bolt", set: create(:catalog_set), number: i.to_s)) }
      create(:mtg_printing, entry: create(:catalog_entry, identity: create(:catalog_identity, name: "Lightning Blast"), name: "Lightning Blast"))
      Catalog::NameIndex.new("mtg").rebuild

      post scanner_readings_path, params: { **drawn_for_household, reading: { name_text: "Lightnlng Bo1t", collector_text: "", key: } }, headers: turbo
      all_printings = html.css("a[href^='#{scanner_printings_path}']")
      expect(all_printings.map { it.text.strip }.uniq).to eq([ "All printings" ])
      expect(kinds(all_printings)).to all(eq("shared"))

      get all_printings.find { it["href"].include?(identity.external_key) }["href"], headers: { "Turbo-Frame" => "scanner_selection" }
      more = html.css("a[href^='#{scanner_printings_path}']")
      expect(more.map(&:text)).to eq([ "Show 20 more" ])
      expect(kinds(more)).to eq([ "shared" ])
    end
  end
end

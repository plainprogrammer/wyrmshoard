require "rails_helper"

# A collector line can name a printing that is not of the primary kind (a token, an art card): spec 163 keeps it, with its
# evidence, and the add refuses it. The pane says so instead of offering buttons that fail (#623; ruled by the
# maintainer, 2026-12-27).
RSpec.describe "Scanner readings of a printing that can't be added", type: :request do
  let(:sentence) { "Tokens, art cards and other extras can't be added to a collection." }
  let(:user) { create(:user) }
  let(:key) { "f" * 32 }

  before { sign_in_as(user) }

  def printing(set_code:, number:, name:, kind:)
    set = create(:catalog_set, code: set_code, name: "#{name} set")
    identity = create(:catalog_identity, name:)
    entry = create(:catalog_entry, identity:, name:, set:, number:, kind:)
    create(:mtg_printing, finishes: %w[nonfoil], entry:).entry
  end

  def read(name_text, collector_text)
    Catalog::NameIndex.new("mtg").rebuild
    post scanner_readings_path, params: { reading: { name_text:, collector_text:, key: } }, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    Nokogiri::HTML5(response.body)
  end

  [ [ "token", "tmom", "3", "Soldier" ], [ "art_card", "amom", "7", "Sea Serpent" ] ].each do |kind, set_code, number, name|
    context "when the collector line names a printing of kind #{kind}" do
      let!(:other) do
        printing(set_code: "mom", number: "123", name: "Lightning Bolt", kind: "card")
        printing(set_code:, number:, name:, kind:)
      end

      it "shows the card with no add button and says why", :aggregate_failures do
        pane = read(name, "T 000#{number}\n#{set_code.upcase} • EN")
        expect(pane.css(".c-scanpane__name").map(&:text)).to eq([ name ])
        expect(pane.css(".c-scanpane__add")).to be_empty
        expect(pane.css(".c-scanpane__note span").map(&:text)).to eq([ sentence ])
      end

      it "keeps the collector line's band, and says why in the sentence that is announced with it", :aggregate_failures do
        template = read(name, "T 000#{number}\n#{set_code.upcase} • EN").at_css(".c-scanpane__card template[data-band]")
        expect(template["data-band"]).to eq("c-band--success")
        expect(template.inner_html).to include("Matched by its collector line", sentence)
      end

      it "offers no add from the printing's frame either", :aggregate_failures do
        get scanner_printings_path, params: { kind: "personal", card: other.identity.external_key, key:, match: other.external_key, band: "collector_line" }
        pane = Nokogiri::HTML5(response.body)
        expect(pane.css(".c-scanpane__add")).to be_empty
        expect(pane.css(".c-scanpane__note span").map(&:text)).to eq([ sentence ])
      end

      it "refuses an add posted for it all the same, recording nothing", :aggregate_failures do
        post scanner_sitting_entries_path, params: { entry: { printing: other.external_key, finish: "nonfoil", reading_key: key } },
          headers: { "Accept" => "text/vnd.turbo-stream.html, text/html" }
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("That card couldn&#39;t be added. Scan it again.")
        expect([ user.account.lots.count, Scanner::SittingEntry.count ]).to eq([ 0, 0 ])
      end
    end
  end
end

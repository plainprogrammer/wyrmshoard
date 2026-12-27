require "rails_helper"

# Spec 163 decisions 3 and 7: a reading and its selection frame, offered in the sitting's language.
RSpec.describe "The scanner's selection in a sitting's language", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:mom) { create(:catalog_set, code: "mom", name: "March of the Machine") }
  let(:identity) { create(:catalog_identity, name: "Lightning Bolt") }

  before do
    bolt_en
    bolt_ja
    Catalog::NameIndex.new("mtg").rebuild
    sign_in_as(user)
  end

  def bolt_en = @bolt_en ||= printing(mom, "123")
  def bolt_ja = @bolt_ja ||= printing(mom, "123", "ja", localized_name: "稲妻")

  def printing(set, number, language = "en", card: identity, localized_name: nil)
    create(:mtg_printing, entry: create(:catalog_entry, identity: card, name: card.name, set:, number:, language:, localized_name:)).entry
  end

  def helix
    @helix ||= printing(mom, "7", card: create(:catalog_identity, name: "Lightning Helix")).tap { Catalog::NameIndex.new("mtg").rebuild }
  end

  def choose(language) = Scanner::Sitting.choose!(account:, language:)
  def key = "f" * 32

  def read(collector_text, name_text: "Lightning Bolt", extra: {})
    post scanner_readings_path, params: { reading: { name_text:, collector_text:, key: }, **extra }, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    html
  end

  def follow(href)
    get href, headers: { "Turbo-Frame" => "scanner_selection" }
    expect(response).to have_http_status(:ok)
    html
  end

  def frame(match:, band: "collector_line", **params)
    follow(scanner_printings_path(card: identity.external_key, key:, match: match.external_key, band:, **params))
  end

  def html = Nokogiri::HTML5(response.body)
  def panels(page) = page.css(".c-scanpane__card")
  def band(panel) = Nokogiri::HTML5.fragment(panel.at_css("template[data-band]").inner_html)
  def sentence(panel) = band(panel).at_css("span").children.select(&:text?).map(&:text).join.strip
  def tail(panel) = band(panel).at_css(".c-sr").text.sub(/\A\.? /, "")
  def tags(panel) = panel.css(".c-tag").map(&:text)
  def notes(panel) = panel.css(".c-scanpane__note").map { it.text.strip }
  def panel_of(page, name) = panels(page).find { it.at_css(".c-scanpane__name").text == name }
  def addresses(page) = page.css("a[href*='/scanner/printings']").map { it["href"] }
  def all_printings(panel) = panel.css("a").find { it.text.strip == "All printings" }["href"]
  def show_more(page) = page.css("a").find { it.text.strip == "Show 20 more" }["href"]

  it "answers a reading in the sitting's language (AC-2.4, AC-2.8)", :aggregate_failures do
    choose("ja")
    first = panels(read("R 0123\nMOM • EN")).first
    expect(tags(first)).to eq([ "MOM · 123", "JA" ])
    heading = first.at_css("h2.c-scanpane__name")
    expect([ heading.text, heading["lang"] ]).to eq([ "稲妻", "ja" ])
    expect(first.at_css("template[data-band]")["data-band"]).to eq("c-band--warning")
    expect(sentence(first)).to eq("Read as English, not Japanese. Check before you add.")
    expect(tail(first)).to eq("Printing 1 of 1: 稲妻, March of the Machine, MOM · 123, Japanese.")
    expect(first.at_css(".c-scanpane__meta")["class"].split).to include("c-scanpane__meta--language")
  end

  it "says a card has no printing (AC-2.3)", :aggregate_failures do
    choose("de")
    page = read("R 0123\nMOM • EN")
    expect(panels(page).map { tags(it) }).to eq([ [ "MOM · 123", "EN" ] ])
    expect(sentence(panels(page).first)).to eq("No German printing of this card.")
    expect(panels(page).first.at_css("h2")["lang"]).to be_nil
    expect(tail(panels(page).first)).to eq("Printing 1 of 1: Lightning Bolt, March of the Machine, MOM · 123, English.")
  end

  it "notes each possible card, and says it in its hidden sentence (AC-2.5, AC-2.8)", :aggregate_failures do
    helix
    choose("ja")
    page = read("MOM • EN", name_text: "Lightning")
    bolt = panel_of(page, "稲妻")
    other = panel_of(page, "Lightning Helix")
    expect([ sentence(bolt), sentence(other) ].uniq).to eq([ "Not sure of this card. Check it against your capture." ])
    expect(notes(bolt)).to eq([ "Read as English, not Japanese." ])
    expect(notes(other)).to eq([ "No Japanese printing of this card.", "Read as English, not Japanese." ])
    expect(other.css(".c-scanpane__details .c-scanpane__note svg").size).to eq(2)
    expect(tail(bolt)).to end_with("March of the Machine, MOM · 123, Japanese. Read as English, not Japanese.")
    expect(tail(other)).to end_with("MOM · 7, English. No Japanese printing of this card. Read as English, not Japanese.")
    expect([ tags(bolt), tags(other) ]).to eq([ [ "MOM · 123", "JA" ], [ "MOM · 7", "EN" ] ])
  end

  describe "the frame keeps the warnings (AC-2.6)" do
    def more_japanese = 22.times { |i| printing(create(:catalog_set, code: "s#{i}"), i.to_s, "ja") }

    it "keeps the read warning through Show 20 more", :aggregate_failures do
      more_japanese
      choose("ja")
      page = read("R 0123\nMOM • EN")
      expect(sentence(panels(page).first)).to eq("Read as English, not Japanese. Check before you add.")
      more = follow(show_more(page))
      expect(panels(more).size).to eq(23)
      expect(sentence(panels(more).first)).to eq("Read as English, not Japanese. Check before you add.")
      expect(panels(more).map { tags(it).last }.uniq).to eq([ "JA" ])
    end

    it "keeps the no-printing warning and the English row through Show 20 more", :aggregate_failures do
      22.times { |i| printing(create(:catalog_set, code: "e#{i}"), i.to_s) }
      choose("de")
      page = read("R 0123\nMOM • EN")
      expect(sentence(panels(page).first)).to eq("No German printing of this card.")
      more = follow(show_more(page))
      expect(panels(more).size).to eq(23)
      expect(sentence(panels(more).first)).to eq("No German printing of this card.")
      expect(panels(more).map { tags(it).last }.uniq).to eq([ "EN" ])
    end

    it "keeps the guess of a printing that is not the twin through Show 20 more", :aggregate_failures do
      bolt_ja.update!(retired_at: 1.day.ago)
      more_japanese
      choose("ja")
      page = read("R 0123 MOM")
      expect(sentence(panels(page).first)).to eq("Printing not confirmed. Swipe to check.")
      expect(sentence(panels(follow(show_more(page))).first)).to eq("Printing not confirmed. Swipe to check.")
    end

    it "keeps each possible card's warnings through All printings", :aggregate_failures do
      helix
      choose("ja")
      page = read("MOM • EN", name_text: "Lightning")
      warned = follow(all_printings(panel_of(page, "稲妻")))
      expect(sentence(panels(warned).first)).to eq("Read as English, not Japanese. Check before you add.")
      none = follow(all_printings(panel_of(page, "Lightning Helix")))
      expect(sentence(panels(none).first)).to eq("No Japanese printing of this card.")
      expect(tags(panels(none).first)).to eq([ "MOM · 7", "EN" ])
    end

    it "opens a printing that is not the twin as a guess from All printings", :aggregate_failures do
      helix
      bolt_ja.update!(retired_at: 1.day.ago)
      printing(create(:catalog_set, code: "sta"), "42", "ja")
      choose("ja")
      page = read("", name_text: "Lightning")
      opened = follow(all_printings(panel_of(page, "Lightning Bolt")))
      expect(tags(panels(opened).first)).to eq([ "STA · 42", "JA" ])
      expect(sentence(panels(opened).first)).to eq("Printing not confirmed. Swipe to check.")
    end
  end

  describe "the statements of a reading (AC-2.9)" do
    def card_with(japanese, code:, name:)
      card = create(:catalog_identity, name:)
      set = create(:catalog_set, code:)
      printing(set, "1", card:)
      printing(set, "1", "ja", card:)
      (japanese - 1).times { |i| printing(create(:catalog_set, code: "#{code[0]}#{i + 10}"), i.to_s, "ja", card:) }
    end

    def statements(code, name, printings)
      count = count_queries { read("R 0001\n#{code} • EN", name_text: name) }
      expect(panels(html).first.at_css(".c-scanpane__position").text).to eq("1 of #{printings} printings")
      count
    end

    it "is the same for 2 and 25 printings", :aggregate_failures do
      card_with(2, code: "aaa", name: "Aardvark Mage")
      card_with(25, code: "zzz", name: "Zephyr Titan")
      Catalog::NameIndex.new("mtg").rebuild
      choose("ja")
      read("R 0001\nAAA • EN", name_text: "Aardvark Mage") # warms what only a first request reads
      few = statements("AAA", "Aardvark Mage", 2)
      expect(few).to be_positive
      expect(statements("ZZZ", "Zephyr Titan", 25)).to eq(few)
    end
  end

  it "leaves a retired printing out of the frame (AC-4.2)", :aggregate_failures do
    bolt_ja.update!(retired_at: 1.day.ago)
    choose("ja")
    page = frame(match: bolt_ja)
    expect(panels(page).map { tags(it) }).to eq([ [ "MOM · 123", "EN" ] ])
    expect(sentence(panels(page).first)).to eq("No Japanese printing of this card.")
  end

  it "ignores an unknown read and takes no language from the request", :aggregate_failures do
    choose("ja")
    page = frame(match: bolt_ja, read: "zz", language: "en")
    expect(panels(page).map { tags(it) }).to eq([ [ "MOM · 123", "JA" ] ])
    expect(sentence(panels(page).first)).to eq("Matched by its collector line")
    expect(sentence(panels(frame(match: bolt_ja, read: [ "en" ])).first)).to eq("Matched by its collector line")
  end

  it "offers English under a dropped language, and Japanese again when it returns (AC-4.2, AC-4.4)", :aggregate_failures do
    choose("ja")
    bolt_ja.update!(retired_at: 1.day.ago) # as a refresh without Japanese does
    dropped = panels(read("R 0123\nMOM")).first
    expect([ tags(dropped), sentence(dropped) ]).to eq([ [ "MOM · 123", "EN" ], "No Japanese printing of this card." ])
    bolt_ja.update!(retired_at: nil)
    back = panels(read("R 0123\nMOM")).first
    expect([ tags(back), sentence(back) ]).to eq([ [ "MOM · 123", "JA" ], "Matched by its collector line" ])
  end

  describe "with no language set the answer is today's (AC-5.1, AC-5.2)" do
    def expect_no_language_words(page)
      expect(panels(page).map { tags(it).size }.max).to eq(1) # the "more printings" panel has no tag
      expect(page.css(".c-scanpane__name[lang], .c-scanpane__note, .c-scanpane__meta--language")).to be_empty
      expect(addresses(page).grep(/[?&]read=/)).to be_empty
    end

    it "offers the English printings only, in today's words", :aggregate_failures do
      22.times { |i| printing(create(:catalog_set, code: "s#{i}"), i.to_s) }
      page = read("R 0123 MOM")
      expect(sentence(panels(page).first)).to eq("Matched by its collector line")
      expect(tail(panels(page).first)).to eq("Printing 1 of 23: Lightning Bolt, March of the Machine, MOM · 123.")
      expect(response.body).not_to include("稲妻")
      expect(addresses(page)).not_to be_empty
      expect_no_language_words(page)
    end

    it "offers a printing read as Japanese first, then English", :aggregate_failures do
      page = read("R 0123\nMOM • JP")
      expect(panels(page).map { it.at_css("h2").text }).to eq([ "稲妻", "Lightning Bolt" ])
      expect(sentence(panels(page).first)).to eq("Matched by its collector line")
      expect(tail(panels(page).first)).to eq("Printing 1 of 2: 稲妻, March of the Machine, MOM · 123.")
      expect_no_language_words(page)
    end

    it "puts no language words on possible cards", :aggregate_failures do
      helix
      page = read("MOM • EN", name_text: "Lightning")
      expect(sentence(panels(page).first)).to eq("Not sure of this card. Check it against your capture.")
      expect(addresses(page).size).to eq(2)
      expect_no_language_words(page)
    end
  end

  describe "the shown field" do
    def shown = html.css("input[type=hidden][name=shown][form=scanner_sitting_form]")

    it "is sent by the reading's answer and the frame", :aggregate_failures do
      read("R 0123\nMOM • EN")
      expect(shown.size).to eq(1)
      expect(shown.first["value"]).to eq("1")
      expect(shown.first.ancestors("turbo-frame").map { it["id"] }).to eq([ "scanner_selection" ])
      frame(match: bolt_en)
      expect(shown.size).to eq(1)
    end

    it "is not in the refusal of a page drawn for the other collection", :aggregate_failures do
      join_household(create(:user), of: user)
      use_household_collection(user)
      get scanner_printings_path(card: identity.external_key, key:, match: bolt_en.external_key, **drawn_for_own), headers: { "Turbo-Frame" => "scanner_selection" }
      expect(html.at_css(".c-status__message--alert")).not_to be_nil
      expect(shown).to be_empty
      read("R 0123\nMOM • EN", extra: drawn_for_own)
      expect(response).to have_http_status(:unprocessable_content)
      expect(shown).to be_empty
    end
  end
end

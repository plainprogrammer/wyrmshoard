require "rails_helper"

# Spec 163 in the browser: a language set in the destination sheet, the offer and the add in it, what a "Set" does to a shown
# result, and the 360px widths FR-3 asks for.
RSpec.describe "A scanner sitting's language in the browser", type: :system do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:identity) { create(:catalog_identity, name: "Lightning Bolt") }
  let(:mom) { create(:catalog_set, code: "mom", name: "March of the Machine", released_on: Date.new(2023, 4, 21)) }

  def printing(set, number, language = "en", card: identity)
    create(:mtg_printing, finishes: %w[nonfoil foil], entry: create(:catalog_entry, identity: card, name: card.name, set:, number:, language:)).entry
  end

  def bolt_ja = @bolt_ja ||= printing(mom, "123", "ja")

  before do
    printing(mom, "123")
    bolt_ja
    create(:catalog_refresh_run, languages: "en,ja")
    Catalog::NameIndex.new("mtg").rebuild
    system_sign_in_as(user)
  end

  def choose(language) = Scanner::Sitting.choose!(account:, language:)

  # The pane at rest: the answer is in, the reader has written the pane's hidden "Done." sentence, and nothing is animating.
  def wait_for_pane
    expect(page).to have_css(".c-scan--result .c-scanpane__item[aria-current='true']", wait: 30)
    expect(page).to have_css("#status .c-sr", text: /\ADone\. /, visible: :all, wait: 30)
    eventually("document.getAnimations().every((animation) => animation.playState !== 'running')")
  end

  def capture(name: "Lightning Bolt", lines: [ "R 0123", "MOM • JP" ])
    show_synthetic_card(name:, lines:)
    click_on "Capture"
    wait_for_pane
  end

  # Fills the destination sheet's fields and taps "Set", leaving the sheet open.
  def set_sitting(fields)
    open_destination unless page.has_css?("dialog#scanner_destination_sheet[open]", wait: 0)
    fields.each { |label, value| select value, from: label }
    within("#scanner_destination_sheet") { click_on "Set" }
  end

  def close_sheet = find("dialog[open]").send_keys(:escape)
  def add_foil = find("button[aria-label='Add Lightning Bolt MOM · 123 Foil']").click
  def region = find("#scanner_destination_status")
  def added_line = "#scanner_added_text"

  it "sets a language and adds a printing in it (AC-1.2, AC-3.1)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one flow: set, capture, add, list
    binder = create(:location, account:, name: "Blue binder")
    visit scanner_path
    page.execute_script("window.__marker = true")
    set_sitting("Language" => "Japanese")
    expect(region).to have_text("Cards you scan now: condition not specified, Japanese, no location.")
    expect(page).to have_css(".c-scan__dest-lang", text: "· JA")
    expect(page.evaluate_script("window.__marker")).to be(true)
    set_sitting("Condition" => "Near mint", "Location" => "Blue binder")
    expect(region).to have_text("Cards you scan now: Near mint, Japanese, in Blue binder.")
    close_sheet
    capture
    add_foil
    expect(page).to have_css(added_line, exact_text: "Added Lightning Bolt MOM · 123, foil", wait: 10)
    expect(account.lots.map { [ it.catalog_entry_id, it.finish, it.quantity, it.condition, it.location_id ] }).to eq([ [ bolt_ja.id, "foil", 1, "near_mint", binder.id ] ])
    open_sitting_list
    expect(page).to have_css("#scanner-sitting-heading", text: "This sitting: 1 card, Near mint, Japanese, in Blue binder")
    expect(page).to have_css("#scanner_sitting li", count: 1, text: "Lightning Bolt")
  end

  it "drops the result when the language changes (AC-3.3)", :aggregate_failures do
    choose("ja")
    visit scanner_path
    capture
    set_sitting("Language" => "English")
    expect(region).to have_text(/Cards you scan now: condition not specified, English\. Scan the card again\.\z/)
    expect(page).to have_no_css(".c-scan--result")
    expect(page).to have_no_css(".c-scanpane__card", visible: :all)
    expect(page).to have_css("canvas.c-scan__frozen[hidden]", visible: :all)
    close_sheet
    expect(page).to have_button("Capture", disabled: false)
    expect(page).to have_css(".c-scan__main", exact_text: "Capture")
    expect(account.lots).to be_empty
  end

  it "keeps the result when only the condition changes (AC-3.4)", :aggregate_failures do
    choose("ja")
    visit scanner_path
    capture
    set_sitting("Condition" => "Near mint")
    expect(region).to have_text("Cards you scan now: Near mint, Japanese.")
    expect(region).to have_no_text("Scan the card again.")
    expect(page).to have_css(".c-scan--result .c-scanpane__card", visible: :all, count: 1)
  end

  it "adds the printing on the button after a change elsewhere (AC-3.5)", :aggregate_failures do
    choose("ja")
    visit scanner_path
    capture
    choose("en")
    add_foil
    expect(page).to have_css(added_line, exact_text: "Added Lightning Bolt MOM · 123, foil, Japanese", wait: 10)
    expect(account.lots.map(&:catalog_entry_id)).to eq([ bolt_ja.id ])
  end

  # The boxes of the top bar's destination button and its language code, and how far the text before the code is cut.
  def destination_boxes
    page.evaluate_script(<<~JS)
      (() => {
        const box = (selector) => { const b = document.querySelector(selector).getBoundingClientRect(); return { left: b.left, right: b.right, width: b.width, height: b.height } }
        const cut = (selector) => { const el = document.querySelector(selector); return el.scrollWidth - el.clientWidth }
        return { button: box(".c-scan__dest"), code: box(".c-scan__dest-lang"), codeCut: cut(".c-scan__dest-lang"), textCut: cut(".c-scan__dest-text"),
                 fits: document.documentElement.scrollWidth <= document.documentElement.clientWidth }
      })()
    JS
  end

  it "keeps the code whole at 360px (AC-1.8)", :aggregate_failures do
    binder = create(:location, account:, name: "The long blue binder on the second shelf of the study")
    Scanner::Sitting.choose!(account:, condition: "near_mint", location: binder, language: "ja")
    open_scanner_frame(width: 360, height: 640)
    within_narrow_frame do
      boxes = destination_boxes
      expect(boxes["textCut"]).to be > 0 # the ellipsis is at work, so the code had to be kept out of it
      expect(boxes["codeCut"]).to be <= 0
      expect(boxes["code"]["width"]).to be > 0
      expect(boxes["code"]["height"]).to be <= 22 # one line: a code that shrank would wrap, "·" above "JA"
      expect(boxes["code"]["left"]).to be >= boxes["button"]["left"]
      expect(boxes["code"]["right"]).to be <= boxes["button"]["right"]
      expect(boxes["fits"]).to be(true)
    end
  end

  # Whether each element the selectors find holds its content with no sideways scroll, and every part of the details line and the
  # notes ends inside it. The document's own width can't show this: the pane and the sheet scroll inside themselves.
  def sideways_overflows(container, parts)
    page.evaluate_script(<<~JS, container, parts)
      (() => {
        const [ container, parts ] = arguments
        const outer = document.querySelector(container)
        const edge = outer.getBoundingClientRect().left + outer.clientWidth
        const past = [...outer.querySelectorAll(parts)].filter((el) => el.offsetParent && el.getBoundingClientRect().right > edge + 0.5)
        return { scrolls: outer.scrollWidth - outer.clientWidth, past: past.map((el) => el.textContent.trim()) }
      })()
    JS
  end

  def pane_overflows = sideways_overflows(".c-scanpane__body", ".c-scanpane__card:not([hidden]) :is(.c-tag, .c-scanpane__position, .c-btn, .c-scanpane__note)")

  def inside = { "scrolls" => 0, "past" => [] }

  # A catalog with Simplified Chinese, whose long name the field and the notes show, a long set code and number, more than 9
  # printings of one card in it, and three cards with none that a partial name makes possible cards.
  def wide_catalog
    long = create(:catalog_set, code: "wwmmw", name: "A set name long enough to wrap on a narrow phone", released_on: Date.new(2024, 1, 1))
    printing(long, "9999★mw")
    printing(long, "9999★mw", "zhs")
    11.times { printing(mom, (200 + it).to_s, "zhs") }
    %w[Bears Fate Ghoul].each_with_index do |word, i|
      printing(long, "888#{i}★mw", card: create(:catalog_identity, name: "Grizzly #{word}"))
    end
    create(:catalog_refresh_run, languages: "en,ja,zhs")
    Catalog::NameIndex.new("mtg").rebuild
    choose("zhs")
  end

  it "keeps the pane and the sheet inside 360px (FR-3)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one frame: a printings row, its sheet, then a row of possible cards
    wide_catalog
    open_scanner_frame(width: 360, height: 640)
    within_narrow_frame do
      capture(lines: [ "R 0999", "WWMMW • EN" ])
      expect(page).to have_css(".c-scanpane__card:not([hidden]) .c-scanpane__position", text: "1 of 12 printings")
      expect(page).to have_css(".c-scanpane__card:not([hidden]) .c-tag", text: "ZHS")
      expect(page).to have_css(".c-scanpane__card:not([hidden]) .c-tag", text: "WWMMW · 9999★mw")
      expect(pane_overflows).to eq(inside)
      open_destination
      expect(page).to have_select("Language", selected: "Simplified Chinese")
      expect(sideways_overflows("#scanner_destination_sheet .c-sheet__body", "select, .c-btn")).to eq(inside)
      close_sheet
      click_on "Scan again"
      capture(name: "Grizzly", lines: [ "R 0999", "MOM • EN" ])
      expect(page).to have_css(".c-scanpane__card:not([hidden]) .c-scanpane__position", text: "1 of 3 possible cards")
      expect(all(".c-scanpane__card:not([hidden]) .c-scanpane__note").map(&:text)).to eq([ "No Simplified Chinese printing of this card.", "Read as English, not Simplified Chinese." ])
      expect(pane_overflows).to eq(inside)
      page.execute_script("const b = document.querySelector('.c-scanpane__body'); b.scrollTop = b.scrollHeight")
      bottoms = page.evaluate_script("['.c-scanpane__card:not([hidden]) .c-scanpane__adds', '.c-scan__bottom'].map((s) => document.querySelector(s).getBoundingClientRect()).map((b, i) => i ? b.top : b.bottom)")
      expect(bottoms.first).to be <= bottoms.last + 0.5
      expect_one_screen(640)
    end
  end
end

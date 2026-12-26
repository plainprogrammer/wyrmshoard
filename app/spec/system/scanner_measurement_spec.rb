require "rails_helper"

RSpec.describe "Scanner measurement mode", type: :system do
  let(:corpus) { Pathname(Dir.mktmpdir("corpus")) }

  around do |example|
    corpus.join("manifest.csv").write("file,set,number,foil\nIMG_1.jpeg,mom,123,no\n")
    Rails.configuration.x.scanner_measurement = { manifest: corpus.join("manifest.csv").to_s, dir: corpus.join("runs/live").to_s }
    example.run
  ensure
    Rails.configuration.x.scanner_measurement = nil
    FileUtils.remove_entry(corpus)
  end

  def capture_lightning_bolt(other_printing: false)
    identity = create(:catalog_identity, name: "Lightning Bolt")
    create(:mtg_printing, finishes: %w[nonfoil foil], entry: create(:catalog_entry, identity:, name: "Lightning Bolt", set: create(:catalog_set, code: "mom"), number: "123"))
    create(:mtg_printing, entry: create(:catalog_entry, identity:, name: "Lightning Bolt", set: create(:catalog_set, code: "m10"), number: "146")) if other_printing
    Catalog::NameIndex.new("mtg").rebuild
    system_sign_in_as(create(:user))
    visit scanner_measurement_path
    show_synthetic_card
    click_on "Capture"
    expect(page).to have_css("#measurement_run_button", text: "All done · 1 of 1 · full", wait: 30, normalize_ws: true)
    find("#measurement_run_button").click
    expect(page).to have_css("#measurement_panel [data-measurement-target=status]", text: "Stored IMG_1.jpeg as the measured capture")
    find("#measurement_sheet .c-sheet__close").click
  end

  # The events the server has written for a row, waited for like a Capybara matcher (they post after the page updates).
  def recorded_events(row, count:)
    page.document.synchronize(10) do
      Scanner::MeasurementRun.current(framing: "full").events(row).tap { raise Capybara::ExpectationNotMet, "#{count} events" if it.size < count }
    end
  end

  def sign_in_with_a_catalog
    identity = create(:catalog_identity, name: "Lightning Bolt")
    create(:mtg_printing, finishes: %w[nonfoil foil], entry: create(:catalog_entry, identity:, name: "Lightning Bolt", set: create(:catalog_set, code: "mom"), number: "123"))
    Catalog::NameIndex.new("mtg").rebuild
    system_sign_in_as(create(:user))
  end

  def choose_shipped_framing
    find("#measurement_run_button").click
    click_on "Shipped framing"
    # The switch is a full-page PATCH and reload (turbo: false), which can pass Capybara's 2 s default on a busy worker.
    expect(page).to have_css("#measurement_run_button", text: "· shipped", wait: 10, normalize_ws: true)
  end

  # Spec 157's examples: a manifest of three rows, or of the files named, and the camera showing Lightning Bolt.
  def write_manifest(*files)
    lines = files.each_with_index.map { |file, index| "#{file},mom,#{123 + index},no\n" }
    corpus.join("manifest.csv").write("file,set,number,foil\n#{lines.join}")
  end

  def visit_three_rows
    write_manifest("IMG_1.jpeg", "IMG_2.jpeg", "IMG_3.jpeg")
    sign_in_with_a_catalog
    visit scanner_measurement_path
    show_synthetic_card
  end

  # The top bar's button, which names the target (nil: "All done"), waited for.
  def expect_target(file, captured, of: 3)
    words = file ? "Next: #{file}" : "All done"
    expect(page).to have_css("#measurement_run_button", text: "#{words} · #{captured} of #{of} · full", wait: 30, normalize_ws: true)
  end

  # Takes a capture and waits for its reading to end with the result showing.
  def capture_and_wait
    click_button "Capture"
    expect(page).to have_button("Scan again", disabled: false, wait: 30)
  end

  def choose_row(file)
    find("#measurement_run_button").click
    find("#measurement_panel select option[value='#{file}']").select_option
    find("#measurement_sheet .c-sheet__close").click
  end

  # The sheet's status line, read with the sheet closed too.
  def expect_sheet_status(words)
    expect(page).to have_css("#measurement_panel [data-measurement-target=status]", text: words, visible: :all, wait: 30)
  end

  def capture_json(file, number = 1) = corpus.join("runs/live/full", file, format("capture-%03d.json", number))

  # Holds every store's request: release_store sends or fails the oldest held one. window.__stores lists the files in the
  # order the page sent their requests.
  def hold_stores
    page.execute_script(<<~JS)
      const send = window.fetch
      window.__stores = []
      window.__held = []
      window.fetch = (url, options) => {
        if (!String(url).includes("/measurement/captures")) return send(url, options)
        window.__stores.push(options.body.get("capture[file]"))
        return new Promise((resolve, reject) => window.__held.push({ send: () => resolve(send(url, options)), fail: () => reject(new TypeError("offline")) }))
      }
    JS
  end

  def release_store(how = :send)
    eventually("window.__held.length > 0", wait: 30)
    page.execute_script("window.__held.shift()[arguments[0]]()", how.to_s)
  end

  # Picks a file that is no picture and chooses a row in the same script, so the row is chosen during the reading.
  def pick_unreadable_file_and_choose(file)
    page.execute_script(<<~JS, file)
      const input = document.querySelector("[data-card-reader-target=picker]")
      const transfer = new DataTransfer()
      transfer.items.add(new File([ "not a picture" ], "card.png", { type: "image/png" }))
      input.files = transfer.files
      input.dispatchEvent(new Event("change", { bubbles: true }))
      const select = document.querySelector("#measurement_panel select")
      select.value = arguments[0]
      select.dispatchEvent(new Event("change", { bubbles: true }))
    JS
  end

  # The page's boxes at a narrow width (spec 157 AC-1.5), read in one script.
  def measurement_fit
    page.evaluate_script(<<~JS)
      (() => {
        const one = (selector) => document.querySelector(selector)
        const box = (selector) => one(selector).getBoundingClientRect()
        const fits = (selector) => one(selector).scrollWidth <= one(selector).clientWidth
        const run = box(".c-scan__run"), runStyle = getComputedStyle(one(".c-scan__run"))
        const range = document.createRange()
        range.selectNodeContents(one(".c-scan__main"))
        const words = range.getBoundingClientRect(), main = box(".c-scan__main")
        return {
          next: one(".c-scan__run-next").textContent, nextUncut: fits(".c-scan__run-next"),
          nextInside: box(".c-scan__run-next").right <= run.right - parseFloat(runStyle.paddingRight) - parseFloat(runStyle.borderRightWidth) + 0.5,
          main: one(".c-scan__main").textContent,
          mainInside: fits(".c-scan__main") && words.left >= main.left && words.right <= main.right && words.top >= main.top && words.bottom <= main.bottom,
          retake: box(".c-scan__retake").width, destination: box(".c-scan__dest").width, torch: box(".c-scan__torch").width,
          topFits: fits(".c-scan__top"), bottomFits: fits(".c-scan__bottom"),
          stage: [ Math.round(box(".c-scan__stage").width), Math.round(box(".c-scan__stage").height) ]
        }
      })()
    JS
  end

  def expect_measurement_fit(target:, main:, stage:)
    page.evaluate_async_script("document.fonts.ready.then(() => arguments[0](true))")
    fit = measurement_fit
    expect(fit).to include("next" => "Next: #{target}", "nextUncut" => true, "nextInside" => true, "main" => main, "mainInside" => true,
      "topFits" => true, "bottomFits" => true, "stage" => stage)
    expect(fit.values_at("retake", "destination", "torch")).to all(be >= 44)
    expect(page_fits_sideways?).to be(true)
  end

  # The drawn guide's box in the stage and the rule's for the framing the page draws, as the page's own geometry module computes it.
  def drawn_and_rule(framing)
    page.evaluate_async_script(<<~JS, framing)
      const [ framing, done ] = arguments
      #{ScannerHelpers::MODULES_JS}
      window.__modules.then(({ geometry }) => {
        const stage = document.querySelector(".c-scan__stage").getBoundingClientRect(), guide = document.querySelector(".c-scan__guide").getBoundingClientRect()
        const rule = geometry.liveGuideRect(stage.width, stage.height, framing)
        done({ drawn: [ guide.width, guide.height ].map((v) => Math.round(v)), rule: [ rule.width, rule.height ].map((v) => Math.round(v)) })
      })
    JS
  end

  it "has the hidden heading and the run sheet's two framing buttons (spec 082 AC-7.1)", :aggregate_failures do
    sign_in_with_a_catalog
    visit scanner_measurement_path
    expect(page).to have_css("main.c-scan h1.c-sr", text: "Measure the scanner", visible: :all)
    expect(page.evaluate_script("(() => { const b = document.querySelector('main.c-scan h1').getBoundingClientRect(); return b.width <= 1 && b.height <= 1 })()")).to be(true)
    find("#measurement_run_button").click
    expect(page).to have_css("dialog#measurement_sheet[open]")
    expect(page).to have_button("Full framing", disabled: true).and have_button("Shipped framing", disabled: false)
  end

  it "shows a capture that couldn't be stored in the pane's region, as well as the sheet's line (spec 082 AC-7.1)", :aggregate_failures do
    sign_in_with_a_catalog
    visit scanner_measurement_path
    show_synthetic_card
    page.execute_script("const send = window.fetch; window.fetch = (url, options) => String(url).includes('/measurement/captures') ? Promise.reject(new TypeError('offline')) : send(url, options)")
    click_on "Capture"
    expect(page).to have_css(".c-scan--result #status", text: "The capture of IMG_1.jpeg wasn't stored, so it doesn't count yet. Store it again.", wait: 30)
    expect(page).to have_css(".c-scanpane__card:not([hidden])", text: "Lightning Bolt")
    expect(page).to have_css("#measurement_panel [data-measurement-target=retry]:not([hidden])", visible: :all)
    expect(corpus.join("runs/live/full/IMG_1.jpeg/capture-001.json")).not_to exist
  end

  it "stores a Skip under the shipped framing's run, and draws that framing's guide (spec 082 AC-7.2)", :aggregate_failures do
    sign_in_with_a_catalog
    visit scanner_measurement_path
    expect(page).to have_css(".c-scan__feed:not([hidden])", wait: 10)
    full = drawn_and_rule("full")
    expect(full["drawn"]).to eq(full["rule"])
    choose_shipped_framing
    expect(page).to have_css(".c-scan__feed:not([hidden])", wait: 10)
    measured = drawn_and_rule("shipped")
    expect(measured["drawn"]).to eq(measured["rule"])
    expect(measured["drawn"]).not_to eq(full["rule"])
    find("#measurement_run_button").click
    click_on "Skip IMG_1.jpeg"
    expect(page).to have_text("Skipped IMG_1.jpeg.")
    expect(corpus.join("runs/live/shipped/IMG_1.jpeg/skipped.json")).to exist
    expect(corpus.join("runs/live/full/IMG_1.jpeg/skipped.json")).not_to exist
  end

  it "stores a capture against the card chosen before the shutter (AC-5.2, AC-5.3)", :aggregate_failures do
    identity = create(:catalog_identity, name: "Lightning Bolt")
    create(:mtg_printing, entry: create(:catalog_entry, identity:, name: "Lightning Bolt", set: create(:catalog_set, code: "mom"), number: "123"))
    Catalog::NameIndex.new("mtg").rebuild
    system_sign_in_as(create(:user))
    visit scanner_measurement_path
    expect(page).to have_css("#measurement_run_button", text: "IMG_1.jpeg · 0 of 1 · full", normalize_ws: true)
    find("#measurement_run_button").click
    expect(page).to have_select("Card to capture", selected: "IMG_1.jpeg · MOM 123 (pending)")
    find("#measurement_sheet .c-sheet__close").click
    show_synthetic_card
    click_on "Capture"
    expect(page).to have_css("#measurement_run_button", text: "All done · 1 of 1 · full", wait: 30, normalize_ws: true)
    find("#measurement_run_button").click
    expect(page).to have_text("Stored IMG_1.jpeg as the measured capture")
    expect(corpus.join("runs/live/full/IMG_1.jpeg/capture-001-collector.png")).to exist
  end

  it "records the add with its rank and the Undo against the capture's reading key (AC-9.2)", :aggregate_failures do
    capture_lightning_bolt
    find("button[aria-label='Add Lightning Bolt MOM · 123 Foil']", wait: 30).click
    expect(page).to have_css("#scanner_added_text", text: "Added Lightning Bolt MOM · 123, foil")
    click_on "Undo"
    expect(page).to have_css("#scanner_added_text", text: "Removed 1 × Lightning Bolt (MOM · 123, Foil)")
    row = Scanner::MeasurementRun.current(framing: "full").row("IMG_1.jpeg")
    capture = Scanner::MeasurementRun.current(framing: "full").captures(row).sole
    expect(capture).to include("reading_key" => match(/\A\h{32}\z/), "outline" => "live")
    events = recorded_events(row, count: 2)
    expect(events.map { it.values_at("kind", "rank") }).to eq([ %w[add 1], [ "undo", nil ] ])
    expect(events.map { it["reading_key"] }).to all(eq(capture["reading_key"]))
  end

  it "records the add of a swiped-to printing with the rank 'other' (spec 088 AC-8.2)", :aggregate_failures do
    capture_lightning_bolt(other_printing: true)
    click_on "Next printing"
    expect(page).to have_css(".c-scanpane__card:not([hidden]) .c-scanpane__position", text: "2 of 2 printings")
    within(".c-scanpane__card:not([hidden])") { first(".c-scanpane__add button").click }
    expect(page).to have_css("#scanner_added_text", text: /\AAdded Lightning Bolt M10 · 146/, wait: 10)
    row = Scanner::MeasurementRun.current(framing: "full").row("IMG_1.jpeg")
    expect(recorded_events(row, count: 1).map { it.values_at("kind", "rank") }).to eq([ %w[add other] ])
  end

  it "keeps the live frame and its guide rect, and still sends only the text and key for the reading (spec 010 AC-3.1, AC-5.5)", :aggregate_failures do
    Rails.configuration.x.scanner_measurement = Rails.configuration.x.scanner_measurement.merge(keep_frames: true)
    capture_lightning_bolt
    capture = Scanner::MeasurementRun.current(framing: "full").captures(Scanner::MeasurementRun.current(framing: "full").row("IMG_1.jpeg")).sole
    expect(capture).to include("frame_width" => 900, "frame_height" => 1200, "guide" => include("width" => be > 0))
    expect(corpus.join("runs/live/full/IMG_1.jpeg/capture-001-frame.png")).to exist
    expect(scanner_sent).to include([ "kind", "reading[name_text]", "reading[collector_text]", "reading[key]" ])
    frames = scanner_sent.select { it.include?("capture[frame]:file") } # file fields are recorded as "<name>:file"
    expect(frames.size).to eq(1)
    expect(frames.sole).to include("capture[guide]", "capture[name_strip]:file")
  end

  it "names the next row, and Retake files a retake under the captured one (spec 157 AC-1.1, AC-2.2 to AC-2.4)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one scenario: capture, Retake, capture again
    visit_three_rows
    expect_target "IMG_1.jpeg", 0
    expect(page).to have_select("Card to capture", selected: "IMG_1.jpeg · MOM 123 (pending)", visible: :all)
    expect(page).to have_no_button("Retake")
    capture_and_wait
    expect_target "IMG_2.jpeg", 1
    sent = scanner_sent.size
    click_on "Retake IMG_1.jpeg"
    expect(page).to have_button("Capture", disabled: false)
    expect(page).to have_no_css(".c-scan--result")
    expect_target "IMG_1.jpeg", 1
    expect(scanner_sent.size).to eq(sent)
    capture_and_wait
    expect_sheet_status "Stored IMG_1.jpeg as a retake."
    expect_target "IMG_2.jpeg", 1
    expect(capture_json("IMG_1.jpeg", 2)).to exist
    expect(capture_json("IMG_2.jpeg")).not_to exist
  end

  it "keeps the target fixed at the shutter when a row is chosen during the reading (spec 157 AC-3.1)", :aggregate_failures do
    visit_three_rows
    page.execute_script(<<~JS)
      document.querySelector("[data-scan-main]").click()
      const select = document.querySelector("#measurement_panel select")
      select.value = "IMG_3.jpeg"
      select.dispatchEvent(new Event("change", { bubbles: true }))
    JS
    expect(page).to have_button("Scan again", disabled: false, wait: 30)
    expect_target "IMG_3.jpeg", 1
    expect(capture_json("IMG_1.jpeg")).to exist
    expect(capture_json("IMG_3.jpeg")).not_to exist
    click_on "Scan again"
    capture_and_wait # the choice stood for this one, and is spent by it
    expect_target "IMG_2.jpeg", 2
    expect(capture_json("IMG_3.jpeg")).to exist
  end

  it "names the next row while a store is unanswered, and sends stores one at a time (spec 157 AC-1.3, AC-3.4)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one scenario: three held stores, released in order
    visit_three_rows
    hold_stores
    capture_and_wait
    expect_target "IMG_2.jpeg", 0
    expect(page).to have_button("Retake IMG_1.jpeg", disabled: false)
    eventually("window.__stores.length === 1", wait: 30)
    click_on "Scan again"
    capture_and_wait
    expect_target "IMG_3.jpeg", 0
    expect(page).to have_button("Retake IMG_2.jpeg", disabled: false)
    click_on "Scan again"
    capture_and_wait
    expect_target nil, 0
    expect(page).to have_button("Retake IMG_3.jpeg")
    expect(page.evaluate_script("window.__stores")).to eq(%w[IMG_1.jpeg])
    release_store :fail # a failed one holds nothing back
    eventually("window.__stores.length === 2", wait: 30)
    release_store
    eventually("window.__stores.length === 3", wait: 30)
    release_store
    expect_target "IMG_1.jpeg", 2
    expect(page.evaluate_script("window.__stores")).to eq(%w[IMG_1.jpeg IMG_2.jpeg IMG_3.jpeg])
    expect(page).to have_button("Retake IMG_3.jpeg")
  end

  it "keeps a chosen row across a redraw, until a Skip (spec 157 AC-1.2)", :aggregate_failures do
    visit_three_rows
    hold_stores
    capture_and_wait
    choose_row "IMG_1.jpeg"
    expect_target "IMG_1.jpeg", 0
    release_store
    expect_target "IMG_1.jpeg", 1
    expect(page).to have_select("Card to capture", selected: "IMG_1.jpeg · MOM 123 (captured)", visible: :all)
    find("#measurement_run_button").click
    click_on "Skip IMG_2.jpeg"
    expect(page).to have_text("Skipped IMG_2.jpeg.")
    find("#measurement_sheet .c-sheet__close").click
    expect_target "IMG_3.jpeg", 1
    expect(page).to have_select("Card to capture", selected: "IMG_3.jpeg · MOM 125 (pending)", visible: :all)
  end

  it "keeps a failed capture for Store again and returns the target to it (spec 157 AC-3.5)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one scenario: store, fail, Skip, Store again
    visit_three_rows
    capture_and_wait
    expect_target "IMG_2.jpeg", 1
    click_on "Scan again"
    # The request goes to a path the app doesn't have, so the page gets a real 404 while __broken stands.
    page.execute_script("const send = window.fetch; window.__broken = true; window.fetch = (url, options) => send(window.__broken && String(url).includes('/measurement/captures') ? `${url}/gone` : url, options)")
    capture_and_wait
    expect(page).to have_css(".c-scan--result #status", text: "The capture of IMG_2.jpeg wasn't stored, so it doesn't count yet. Store it again.", wait: 30)
    expect_target "IMG_2.jpeg", 1
    expect(page).to have_button("Retake IMG_1.jpeg")
    page.execute_script("window.__broken = false")
    find("#measurement_run_button").click
    click_on "Skip IMG_2.jpeg"
    expect(page).to have_text("Skipped IMG_2.jpeg.")
    expect(capture_json("IMG_2.jpeg")).not_to exist
    click_on "Store again"
    expect_sheet_status "Stored IMG_2.jpeg as the measured capture."
    expect(page).to have_no_button("Store again")
    find("#measurement_sheet .c-sheet__close").click
    expect_target "IMG_3.jpeg", 2
    expect(page).to have_button("Retake IMG_2.jpeg")
    expect(capture_json("IMG_2.jpeg")).to exist
    expect(capture_json("IMG_3.jpeg")).not_to exist
  end

  it "drops the held capture once a later one starts its store (spec 157 AC-3.5)", :aggregate_failures do
    visit_three_rows
    hold_stores
    capture_and_wait
    release_store :fail
    expect(page).to have_css("[data-measurement-target=retry]:not([hidden])", visible: :all, wait: 30)
    click_on "Scan again"
    capture_and_wait
    expect(page).to have_css("[data-measurement-target=retry][hidden]", visible: :all) # while the later store is unanswered
    release_store
    expect_target "IMG_2.jpeg", 1
    expect(capture_json("IMG_1.jpeg", 2)).not_to exist
  end

  it "counts a store sent to sign-in as failed (spec 157 AC-3.5)", :aggregate_failures do
    visit_three_rows
    hold_stores
    capture_and_wait
    Session.destroy_all # signed out elsewhere while the store waits: the app answers it with a redirect
    release_store
    expect(page).to have_css(".c-scan--result #status", text: "The capture of IMG_1.jpeg wasn't stored", wait: 30)
    expect_target "IMG_1.jpeg", 0
    expect(page).to have_css("[data-measurement-target=retry]:not([hidden])", visible: :all)
    expect(page).to have_no_button("Retake")
    expect(capture_json("IMG_1.jpeg")).not_to exist
  end

  it "counts an error page at 422 as a failed store, not a refusal (spec 157 AC-3.5, AC-3.6)", :aggregate_failures do
    visit_three_rows
    page.execute_script("const send = window.fetch; window.fetch = (url, options) => String(url).includes('/measurement/captures') ? Promise.resolve(new Response('<html></html>', { status: 422, headers: { 'Content-Type': 'text/html' } })) : send(url, options)")
    capture_and_wait
    expect(page).to have_css(".c-scan--result #status", text: "The capture of IMG_1.jpeg wasn't stored", wait: 30)
    expect(page).to have_css("[data-measurement-target=retry]:not([hidden])", visible: :all)
    expect_target "IMG_1.jpeg", 0
  end

  it "offers nothing after a refusal, and follows the run as the server has it (spec 157 AC-3.6)", :aggregate_failures do
    visit_three_rows
    capture_and_wait
    expect_target "IMG_2.jpeg", 1
    stub_const("Scanner::MeasurementRun::MAX_STRIP_BYTES", 1) # the server refuses the next store with a 422
    click_on "Scan again"
    capture_and_wait
    expect_sheet_status "A strip wasn't a PNG"
    expect(page).to have_css("[data-measurement-target=retry][hidden]", visible: :all)
    expect_target "IMG_2.jpeg", 1
    expect(page).to have_button("Retake IMG_1.jpeg")
    expect(capture_json("IMG_2.jpeg")).not_to exist
  end

  it "stores nothing with no card chosen, and says so (spec 157 AC-1.4, AC-3.3)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one scenario: an answer with a pane, then one without
    no_card = "No card is chosen, so this capture wasn't stored. Choose one in Measured run."
    write_manifest("IMG_1.jpeg", "IMG_2.jpeg", "IMG_3.jpeg")
    Scanner::MeasurementRun.current(framing: "full").then { |run| run.rows.each { run.skip!(it) } }
    sign_in_with_a_catalog
    visit scanner_measurement_path
    expect_target nil, 0
    expect(page).to have_select("Card to capture", selected: "Choose a card", visible: :all)
    expect(page).to have_css("#measurement_panel option[value=''][disabled]", visible: :all)
    show_synthetic_card
    capture_and_wait
    expect(page).to have_css(".c-scan--result #status", text: no_card)
    expect_sheet_status no_card
    expect_target nil, 0
    click_on "Scan again"
    # A card the catalog doesn't have opens no pane, and the note doesn't open one.
    show_synthetic_card(name: "Zzzz Qqqqq", lines: [])
    click_on "Capture"
    expect(page).to have_css("[data-scan-main][aria-busy=false]", wait: 30)
    expect(page).to have_no_css(".c-scan--result")
    expect(page).to have_css("#status", exact_text: "", visible: :all)
    expect_sheet_status no_card
    expect(scanner_sent.count { it.include?("reading[name_text]") }).to eq(2)
    expect(scanner_sent.flatten).not_to include("capture[file]")
    expect(corpus.glob("runs/live/full/*/capture-*")).to be_empty
  end

  it "keeps the choice when the reading fails (spec 157 AC-3.2)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one scenario: both ways a reading fails, then one that doesn't
    visit_three_rows
    choose_row "IMG_2.jpeg"
    camera = "window.Stimulus.getControllerForElementAndIdentifier(document.querySelector('.c-scan'), 'camera')"
    page.execute_script("#{camera}.grab = () => { throw new Error('no frame') }")
    click_on "Capture"
    expect(page).to have_css("#scanner_status_text", text: "The card couldn't be read.")
    expect_target "IMG_2.jpeg", 0
    pick_unreadable_file_and_choose "IMG_3.jpeg"
    expect(page).to have_css("#scanner_status_text", text: "The card couldn't be read.")
    expect(page).to have_css("[data-scan-main][aria-busy=false]")
    expect_target "IMG_3.jpeg", 0
    expect(scanner_sent.flatten).not_to include("capture[file]")
    page.execute_script("delete #{camera}.grab")
    capture_and_wait
    expect_target "IMG_1.jpeg", 1
    expect(capture_json("IMG_3.jpeg")).to exist
  end

  it "disables Retake while a card is being read (spec 157 AC-2.5)", :aggregate_failures do
    visit_three_rows
    hold_readings
    click_on "Capture"
    expect_target "IMG_2.jpeg", 1 # stored and redrawn while the reading is still held
    expect(page).to have_button("Retake IMG_1.jpeg", disabled: true)
    eventually("!!window.__release", wait: 30)
    page.execute_script("window.__release()")
    expect(page).to have_button("Retake IMG_1.jpeg", disabled: false, wait: 30)
  end

  it "takes the target at a photo pick (spec 157 AC-3.1, the photo replay)", :aggregate_failures do
    visit_three_rows
    # Chooses a row right after the picker's own handler has started the reading.
    page.execute_script(<<~JS)
      document.querySelector("[data-card-reader-target=picker]").addEventListener("change", () => {
        const select = document.querySelector("#measurement_panel select")
        select.value = "IMG_3.jpeg"
        select.dispatchEvent(new Event("change", { bubbles: true }))
      }, { once: true })
    JS
    pick_synthetic_photo
    expect_target "IMG_3.jpeg", 1
    expect_sheet_status "Stored IMG_1.jpeg as the measured capture."
    expect(capture_json("IMG_1.jpeg")).to exist
    expect(capture_json("IMG_3.jpeg")).not_to exist
  end

  it "fits the target and the buttons at 360px (spec 157 AC-1.5)", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one page measured before and with a result
    write_manifest("IMG_1234.jpeg", "IMG_1235.jpeg", "IMG_1236.jpeg")
    sign_in_with_a_catalog
    expect(open_scanner_frame(width: 360, height: 640)).to eq(360)
    stage = within_narrow_frame { page.evaluate_script("(() => { const b = document.querySelector('.c-scan__stage').getBoundingClientRect(); return [ Math.round(b.width), Math.round(b.height) ] })()") }
    expect(open_scanner_frame(width: 360, height: 640, path: scanner_measurement_path)).to eq(360)
    within_narrow_frame do
      show_synthetic_card(torch: true)
      capture_and_wait
      find("button[aria-label='Add Lightning Bolt MOM · 123 Foil']", wait: 30).click
      expect(page).to have_css(".c-scan__done").and have_css(".c-scan__torch:not([hidden])")
      expect_target "IMG_1235.jpeg", 1
      expect_measurement_fit(target: "IMG_1235.jpeg", main: "Capture", stage:)
      capture_and_wait
      expect_target "IMG_1236.jpeg", 2
      expect(page).to have_button("Retake IMG_1235.jpeg").and have_css(".c-scan__done")
      expect_measurement_fit(target: "IMG_1236.jpeg", main: "Scan again", stage:)
    end
  end
end

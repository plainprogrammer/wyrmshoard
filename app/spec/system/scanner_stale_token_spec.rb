require "rails_helper"

# What the scanner's Turbo forms (Add, "Set", Undo) say when the app's Turbo Stream doesn't come back (#612). With an
# authenticity token that no longer matched, Rails' error page at 422 made Turbo reload the scanner: the reading went and
# nothing was said. Forgery protection is on here, and the token goes stale as it can in use: the browser drops the app's
# session cookie while the sign-in cookie stays. A refused request saved nothing; after a server or network failure it may
# have, so the sentence doesn't claim otherwise. An ended session and the app's own refusals answer as before.
RSpec.describe "The scanner's forms when the app doesn't answer", type: :system do
  let(:user) { create(:user) }

  around do |example|
    protecting = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    example.run
  ensure
    ActionController::Base.allow_forgery_protection = protecting
  end

  before do
    identity = create(:catalog_identity, name: "Lightning Bolt")
    mom = create(:catalog_set, code: "mom", name: "March of the Machine")
    create(:mtg_printing, finishes: %w[nonfoil foil], entry: create(:catalog_entry, identity:, name: "Lightning Bolt", set: mom, number: "123"))
    Catalog::NameIndex.new("mtg").rebuild
    system_sign_in_as(user)
    visit scanner_path
  end

  def foil_button = "button[aria-label='Add Lightning Bolt MOM · 123 Foil']"

  def read_card
    show_synthetic_card
    click_on "Capture"
    expect(page).to have_css(foil_button, wait: 30)
  end

  def add_card
    read_card
    find(foil_button).click
    expect(page).to have_css("#scanner_added_text", text: "Added Lightning Bolt MOM · 123, foil")
  end

  # Loses the Rails session, and with it the token every form and the page's meta tag were drawn with; a mark on the
  # window shows afterwards whether the page was reloaded.
  def make_the_token_stale
    expect(page.driver.browser.manage.all_cookies.map { it[:name] }).to include("_wyrms_hoard_session")
    page.driver.browser.manage.delete_cookie("_wyrms_hoard_session")
    page.execute_script("window.__marker = 'still here'")
  end

  def expect_no_reload
    expect(page.evaluate_script("window.__marker")).to eq("still here")
    expect(page.evaluate_script("window.__tracks.length === 1 && window.__tracks[0].readyState === 'live'")).to be(true)
  end

  # Answers the next POSTs in the page as a server's error page or a dropped connection would.
  def fail_posts(kind)
    page.execute_script(<<~JS, kind)
      const kind = arguments[0], send = window.fetch
      window.__marker = "still here"
      window.fetch = (url, options = {}) => String(options.method).toUpperCase() !== "POST" ? send(url, options)
        : kind === "network" ? Promise.reject(new TypeError("offline"))
        : Promise.resolve(new Response("<html><body>Something went wrong</body></html>", { status: 500, headers: { "Content-Type": "text/html; charset=UTF-8" } }))
    JS
  end

  # Holds the next POST until window.__release() sends it on, or window.__drop() fails it as a lost connection would.
  def hold_posts
    page.execute_script(<<~JS)
      const send = window.fetch
      window.__unheld = send
      window.__marker ||= "still here"
      window.fetch = (url, options = {}) => String(options.method).toUpperCase() !== "POST" ? send(url, options)
        : new Promise((resolve, reject) => { window.__release = () => resolve(send(url, options)); window.__drop = () => reject(new TypeError("offline")) })
    JS
  end

  def held(action)
    eventually("typeof window.__release === 'function'")
    page.execute_script("window.__#{action}()")
  end

  def choose_near_mint
    show_synthetic_card
    open_destination
    select "Near mint (NM)", from: "Condition"
  end

  def list_status = "dialog#scanner_list_sheet[open] #scanner_list_status"

  def destination_status = "dialog#scanner_destination_sheet[open] #scanner_destination_status"

  def undo_in_sheet = within("dialog#scanner_list_sheet") { find(".c-scanner__undo button").click }

  context "with a token that no longer matches" do
    it "says that an add failed and keeps the reading", :aggregate_failures do
      read_card
      make_the_token_stale
      find(foil_button).click
      expect(page).to have_css("#status .c-status__message--alert", text: "That card wasn't added. Reload the page, then scan it again.")
      expect(page).to have_css(".c-scanpane__card:not([hidden]) .c-scanpane__name", text: "Lightning Bolt")
      expect(page).to have_css("#{foil_button}:not([disabled])")
      expect_no_reload
      expect(user.account.lots).to be_empty
    end

    it "adds once after the reload the sentence asks for", :aggregate_failures do
      read_card
      make_the_token_stale
      find(foil_button).click
      expect(page).to have_css("#status", text: "That card wasn't added.")
      visit scanner_path
      add_card
      expect(user.account.lots.sum(:quantity)).to eq(1)
    end

    it "says that Set failed, in the destination sheet", :aggregate_failures do
      show_synthetic_card
      open_destination
      select "Near mint (NM)", from: "Condition"
      make_the_token_stale
      click_on "Set"
      expect(page).to have_css(destination_status, text: "That wasn't set. Reload the page and set it again.")
      expect(page).to have_select("Condition", selected: "Near mint (NM)")
      expect(page.evaluate_script("document.activeElement.value")).to eq("Set")
      expect_no_reload
      expect(user.account.scanner_sitting).to be_nil
    end

    it "says that an Undo from the after-add line failed", :aggregate_failures do
      add_card
      make_the_token_stale
      click_on "Undo"
      expect(page).to have_css("#scanner_added_text", text: "That add wasn't undone. Reload the page and try again.")
      expect_no_reload
      expect(user.account.lots.sum(:quantity)).to eq(1)
    end

    it "says that an Undo from the list sheet failed, in that sheet", :aggregate_failures do
      add_card
      open_sitting_list
      make_the_token_stale
      undo_in_sheet
      expect(page).to have_css(list_status, text: "That add wasn't undone. Reload the page and try again.")
      expect_no_reload
      expect(user.account.lots.sum(:quantity)).to eq(1)
    end
  end

  [ "server", "network" ].each do |kind|
    context "with a #{kind} failure" do
      it "says that Set may not have been saved, in the destination sheet, and keeps the page", :aggregate_failures do
        choose_near_mint
        fail_posts(kind)
        click_on "Set"
        expect(page).to have_css(destination_status, text: "That may not have been set. Reload the page to check.")
        expect_no_reload
      end

      it "says that an Undo from the after-add line may not have happened", :aggregate_failures do
        add_card
        fail_posts(kind)
        click_on "Undo"
        expect(page).to have_css("#scanner_added_text", text: "That add may not have been undone. Reload the page to check.")
        expect_no_reload
      end

      it "says that an Undo from the list sheet may not have happened, in that sheet", :aggregate_failures do
        add_card
        open_sitting_list
        fail_posts(kind)
        undo_in_sheet
        expect(page).to have_css(list_status, text: "That add may not have been undone. Reload the page to check.")
        expect_no_reload
      end
    end
  end

  context "with a page the app didn't send at 200" do
    it "says that an add may have failed and hands the buttons back", :aggregate_failures do
      read_card
      page.execute_script("const send = window.fetch; window.fetch = (url, options = {}) => String(options.method).toUpperCase() !== 'POST' ? send(url, options) : Promise.resolve(new Response('<html></html>', { headers: { 'Content-Type': 'text/html' } }))")
      find(foil_button).click
      expect(page).to have_css("#status", text: "That card wasn't added. Check your connection, then tap its add button again.")
      expect(page).to have_css("#{foil_button}:not([disabled])")
    end
  end

  # The answer can arrive after the collector has moved on; the sentence is then said where they are.
  context "when the collector has moved on before the answer" do
    it "says that Set failed on the line over the camera, once its sheet is closed", :aggregate_failures do
      choose_near_mint
      make_the_token_stale
      hold_posts
      click_on "Set"
      find("dialog[open]").send_keys(:escape)
      held(:release)
      expect(page).to have_css("#scanner_added_text", text: "That wasn't set. Reload the page and set it again.")
      expect_no_reload
    end

    it "says that an Undo from the list failed on the line over the camera, once its sheet is closed", :aggregate_failures do
      add_card
      open_sitting_list
      make_the_token_stale
      hold_posts
      undo_in_sheet
      find("dialog[open]").send_keys(:escape)
      held(:release)
      expect(page).to have_css("#scanner_added_text", text: "That add wasn't undone. Reload the page and try again.")
      expect_no_reload
    end

    it "leaves no Undo of another add beside a sentence on that line", :aggregate_failures do
      add_card
      add_card
      expect(page).to have_css("#scanner_added_action button", text: "Undo")
      open_sitting_list
      make_the_token_stale
      hold_posts
      within("dialog#scanner_list_sheet") { all(".c-scanner__undo button").last.click }
      find("dialog[open]").send_keys(:escape)
      held(:release)
      expect(page).to have_css("#scanner_added_text", text: "That add wasn't undone.")
      expect(page).to have_no_css("#scanner_added_action button")
    end

    it "says that an add was refused after Scan again took its button away", :aggregate_failures do
      read_card
      make_the_token_stale
      hold_posts
      find(foil_button).click
      click_on "Scan again"
      held(:release)
      expect(page).to have_css("#scanner_added_text", text: "That card wasn't added. Reload the page, then scan it again.")
      expect_no_reload
      expect(user.account.lots).to be_empty
    end

    it "asks for a check before a rescan when the connection drops after Scan again", :aggregate_failures do
      read_card
      hold_posts
      find(foil_button).click
      click_on "Scan again"
      held(:drop)
      expect(page).to have_css("#scanner_added_text", text: "That card may not have been added. Check your list before you scan it again.")
      expect_no_reload
    end
  end

  # An add can be saved and its answer lost; a refusal of the retry then speaks for the retry alone.
  it "doesn't say a card wasn't added when an earlier tap for the same reading may have saved it", :aggregate_failures do
    read_card
    hold_posts
    find(foil_button).click
    held(:drop)
    expect(page).to have_css("#status", text: "That card wasn't added. Check your connection")
    page.execute_script("window.fetch = window.__unheld")
    make_the_token_stale
    find(foil_button).click
    expect(page).to have_css("#status", text: "That card may not have been added. Reload the page, then check your list before you scan it again.")
    expect_no_reload
  end

  # The answers that already worked, which saying a failure must not take over (#612).
  context "with an ended session" do
    it "sends Set to sign in" do
      choose_near_mint
      page.driver.browser.manage.delete_cookie("session_id")
      click_on "Set"
      expect(page).to have_button("Sign in")
    end

    it "sends an Undo to sign in" do
      add_card
      page.driver.browser.manage.delete_cookie("session_id")
      click_on "Undo"
      expect(page).to have_button("Sign in")
    end
  end

  context "when the app refuses with its own message" do
    it "shows it for an add" do
      read_card
      Catalog::Entry.find_by!(number: "123").update!(retired_at: Time.current)
      find(foil_button).click
      expect(page).to have_css("#status", text: "That card couldn't be added. Scan it again.")
    end

    it "shows it for Set" do
      binder = create(:location, account: user.account, name: "Blue binder")
      visit scanner_path
      show_synthetic_card
      open_destination
      select "Blue binder", from: "Location"
      binder.destroy!
      click_on "Set"
      expect(page).to have_css(destination_status, text: "That location isn't one of yours any more. Choose again.")
    end

    it "shows it for an Undo" do
      add_card
      user.account.scanner_sitting.entries.sole.undo!
      click_on "Undo"
      expect(page).to have_css("#scanner_added_text", text: "That card was already undone.")
    end
  end
end

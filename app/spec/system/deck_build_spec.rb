require "rails_helper"

# Spec 173 AC-1.4, AC-2.16, AC-2.17, AC-6.1, AC-6.2: the build page in a browser, with scripting on and off.
RSpec.describe "Build mode in the browser", type: :system do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:, name: "Izzet Tempo") }

  def printing(name)
    entry = create(:catalog_entry, name:, identity: create(:catalog_identity, name:))
    create(:mtg_printing, entry:, faces: [ { "name" => name, "type_line" => "Instant", "mana_cost" => "{R}", "image_uris" => {} } ])
    entry
  end

  def own(zone, name, quantity: 1) = create_lot_in_zone(deck, zone, entry: printing(name), quantity:, finish: "nonfoil")

  def row_id(lot) = "build-row-#{lot.location_id}-#{lot.catalog_entry_id}"

  # Three rows of Main, in the order the page draws them.
  def three_rows = [ "Ash Bolt", "Birch Bolt", "Cedar Bolt" ].map { own("main", it) }

  def focus_on(selector) = have_css("#{selector}:focus")

  def cut_of(lot) = find("##{row_id(lot)}-cut")

  # Counts the forms Turbo sends from here on, on a page it updates in place.
  def count_sends
    page.execute_script("window.sends = 0; document.addEventListener('turbo:submit-start', () => window.sends++)")
  end

  def sends = page.evaluate_script("window.sends")

  # A page low and narrow enough to scroll, with a row's button in the middle of it.
  def centre(selector) = page.execute_script("document.querySelector(arguments[0]).scrollIntoView({ block: 'center' })", selector)

  def scroll_top = page.evaluate_script("window.scrollY")

  describe "with scripting" do
    before { system_sign_in_as(user) }

    it "updates in place, keeps the scroll position, and announces the action", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one press and everything it must leave as it was
      lots = ("a".."l").map { own("main", "Bolt #{it}") }
      page.current_window.resize_to(500, 640)
      visit deck_build_path(deck)
      page.execute_script("window.marker = 'kept'; document.querySelector('.c-lastaction').marker = 'kept'")
      centre("##{row_id(lots[6])}-cut")
      before = scroll_top

      cut_of(lots[6]).click

      expect(page).to have_no_css("##{row_id(lots[6])}")
      expect(page).to focus_on("##{row_id(lots[7])}-cut")
      expect(before).to be_positive
      expect(scroll_top).to eq(before)
      expect(page.evaluate_script("window.marker")).to eq("kept")
      # The status region is the one that was on the page, so what is written into it is announced.
      expect(page.evaluate_script("document.querySelector('.c-lastaction').marker")).to eq("kept")
      expect(page).to have_css("[role=status] .c-lastaction__text", text: "Cut Bolt g to no location.")
      expect(page).to have_css(".c-buildsum__count", text: "Main 11 of 60")
      expect(page).to have_css(".c-zonetabs a[aria-current=true] .c-zonetabs__count", text: "11")
    end

    it "keeps focus on the pressed button, or moves to the next row's", :aggregate_failures do
      first, middle, last = three_rows
      middle.update!(quantity: 3)
      visit deck_build_path(deck)

      find("##{row_id(middle)}-fewer").click
      expect(page).to have_css("##{row_id(middle)} .c-stepper__count", text: "2")
      expect(page).to focus_on("##{row_id(middle)}-fewer")

      cut_of(middle).click
      expect(page).to focus_on("##{row_id(last)}-cut")

      find("##{row_id(last)}-move-considering").send_keys(:enter)
      expect(page).to focus_on("##{row_id(first)}-move-considering")

      find("##{row_id(first)}-move-considering").send_keys(:enter)
      expect(page).to focus_on("#build-zone-#{first.location_id} .c-zone__empty")
    end

    it "goes to the next row when the pressed button is left disabled", :aggregate_failures do
      first, second = [ "Ash Bolt", "Birch Bolt" ].map { own("main", it, quantity: 3) }
      [ first, second ].each { create(:lot, account:, entry: it.entry, quantity: 2, finish: "nonfoil") }
      visit deck_build_path(deck)

      find("##{row_id(first)}-more").send_keys(:enter)

      expect(page).to have_css("##{row_id(first)}-more[disabled]")
      expect(page).to focus_on("##{row_id(second)}-more")
    end

    it "shows a refusal in view and leaves focus on the pressed button", :aggregate_failures do
      lots = ("a".."l").map { own("main", "Bolt #{it}") }
      page.current_window.resize_to(500, 640)
      visit deck_build_path(deck)
      lots[6].update!(quantity: 2)
      centre("##{row_id(lots[6])}-cut")

      cut_of(lots[6]).click

      expect(page).to have_css("#status .c-status__message--alert", text: Deck::Build::Action::CHANGED)
      expect(page).to focus_on("##{row_id(lots[6])}-cut")
      expect(page.evaluate_script(<<~JS)).to be(true)
        (() => {
          const box = document.querySelector("#status .c-status__message--alert").getBoundingClientRect()
          return box.top >= 0 && box.bottom <= window.innerHeight
        })()
      JS
    end

    it "keeps focus by the row when the action is undone", :aggregate_failures do
      _first, middle, = three_rows
      visit deck_build_path(deck)

      cut_of(middle).click
      expect(page).to have_no_css("##{row_id(middle)}")
      find("#build-undo").send_keys(:enter)

      expect(page).to have_css(".c-lastaction__text", text: "Undone: Birch Bolt is back as it was.")
      expect(page).to focus_on("##{row_id(middle)}-cut")
    end

    it "ignores a second press on the row that took its place", :aggregate_failures do
      stub_const("DeckBuildsHelper::GUARD_MILLISECONDS", 60_000)
      first, second, third = three_rows
      visit deck_build_path(deck)
      count_sends

      cut_of(first).click
      expect(page).to focus_on("##{row_id(second)}-cut")
      cut_of(second).click
      find("#build-undo").click

      expect(sends).to eq(1)

      cut_of(second).send_keys(:enter)

      expect(page).to focus_on("##{row_id(third)}-cut")
      expect(page).to have_no_css("##{row_id(second)}")
      expect(sends).to eq(2)
    end

    it "lets the stepper be pressed again on the same row", :aggregate_failures do
      stub_const("DeckBuildsHelper::GUARD_MILLISECONDS", 60_000)
      lot = own("main", "Ash Bolt", quantity: 3)
      visit deck_build_path(deck)

      find("##{row_id(lot)}-fewer").click
      expect(page).to have_css("##{row_id(lot)} .c-stepper__count", text: "2")
      find("##{row_id(lot)}-fewer").click

      expect(page).to have_css("##{row_id(lot)} .c-stepper__count", text: "1")
    end

    it "lets every press act after the moment", :aggregate_failures do
      stub_const("DeckBuildsHelper::GUARD_MILLISECONDS", 0)
      first, second, third = three_rows
      visit deck_build_path(deck)

      cut_of(first).click
      expect(page).to focus_on("##{row_id(second)}-cut")
      cut_of(second).click

      expect(page).to focus_on("##{row_id(third)}-cut")
      expect(page).to have_no_css("##{row_id(second)}")
    end

    it "acts once for a held Enter, and at once for separate presses", :aggregate_failures do
      first, second, third = three_rows
      visit deck_build_path(deck)
      count_sends
      cut_of(first).execute_script("this.focus()")

      held = cut_of(first).evaluate_script(<<~JS)
        !this.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", repeat: true, bubbles: true, cancelable: true }))
      JS

      expect(held).to be(true)
      expect(sends).to eq(0)
      expect(page).to have_css("##{row_id(first)}")

      cut_of(first).send_keys(:enter)
      expect(page).to focus_on("##{row_id(second)}-cut")
      cut_of(second).send_keys(:enter)

      expect(page).to focus_on("##{row_id(third)}-cut")
      expect(sends).to eq(2)
    end

    it "does not walk tabs on Back", :aggregate_failures do
      own("sideboard", "Ash Bolt")
      page.current_window.resize_to(500, 900)
      visit deck_path(deck)
      click_link "Build"
      expect(page).to have_css(".c-zonetabs")
      find(".c-zonetabs a", text: "Sideboard").click
      expect(page).to have_css(".c-zonetabs a[aria-current=true]", text: "Sideboard")
      expect(page).to have_current_path(deck_build_path(deck, zone: "sideboard"))
      find(".c-zonetabs a", text: "Considering").click
      expect(page).to have_css(".c-zonetabs a[aria-current=true]", text: "Considering")
      wait_for_turbo_idle

      page.go_back

      expect(page).to have_current_path(deck_path(deck))
    end
  end

  describe "without scripting" do
    before { driven_by :rack_test } # before the sign-in, or it goes through Firefox

    it "works with scripting off", :aggregate_failures do # rubocop:disable RSpec/ExampleLength -- one walk through every control
      expect(page.driver).to be_a(Capybara::RackTest::Driver)
      box = create(:location, account:, name: "Bulk box 2")
      bolt = own("main", "Ash Bolt", quantity: 3)
      spare = create(:lot, account:, entry: bolt.entry, quantity: 1, finish: "nonfoil", location: create(:location, account:, name: "Binder 2"))
      other = own("main", "Birch Bolt")
      system_sign_in_as(user)
      visit deck_path(deck)

      click_link "Build"
      click_link "Change", match: :first
      select "Bulk box 2", from: "Cuts go to"
      click_button "Save"
      expect(page).to have_css(".c-buildbar__cuts", text: "Cuts go to Bulk box 2")

      find("##{row_id(other)}-cut").click
      expect(page).to have_css(".c-lastaction__text", text: "Cut Birch Bolt to Bulk box 2.")
      expect(account.lots.where(location: box).sum(:quantity)).to eq(1)

      find("#build-undo").click
      expect(page).to have_css(".c-lastaction__text", text: "Undone: Birch Bolt is back as it was.")

      find("##{row_id(other)}-move-considering").click
      expect(page).to have_css(".c-lastaction__text", text: "Moved Birch Bolt to Considering.")

      find("##{row_id(bolt)}-more").click
      expect(page).to have_css(".c-lastaction__text", text: "Added 1 Ash Bolt from #{spare.location.name}.")

      find("##{row_id(bolt)}-fewer").click
      expect(page).to have_css(".c-lastaction__text", text: "Took 1 Ash Bolt out to Bulk box 2.")
      expect(page).to have_css("##{row_id(bolt)} .c-stepper__count", text: "3")

      within(".c-zonetabs") { click_link "Considering" }
      expect(page).to have_current_path(deck_build_path(deck, zone: "considering"))
      expect(page).to have_css(".c-buildzone.is-current h2", text: "Considering")

      click_button "Done", match: :first
      expect(page).to have_current_path(deck_path(deck))
      expect(Deck::BuildSitting.of(account:, user:, deck:)).to be_nil
    end
  end
end

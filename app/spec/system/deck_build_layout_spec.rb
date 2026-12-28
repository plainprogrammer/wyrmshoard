require "rails_helper"

# Spec 173 AC-1.1, AC-1.5, AC-6.3: the build page's widths, themes, targets and focus, measured on the page itself.
RSpec.describe "Build mode layout", type: :system do
  include DesignSystemProbe

  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:, name: longest("Thistledown"), format: "modern") }
  let(:commander_deck) { create(:deck, account:, name: "Hollow Moor", format: "commander") }
  let(:place) { create(:location, account:, name: longest("Understairsbox")) }

  # Sixty characters with no space, the worst a name can be at a narrow width.
  def longest(start) = start.ljust(60, "ashwillowmoor")

  def printing(name, type_line: "Instant")
    entry = create(:catalog_entry, name:, identity: create(:catalog_identity, name:))
    create(:mtg_printing, entry:, faces: [ { "name" => name, "type_line" => type_line, "mana_cost" => "{2}{R}{R}", "image_uris" => {} } ])
    entry
  end

  def own(zone, entry, quantity: 1, of: deck) = create_lot_in_zone(of, zone, entry:, quantity:, finish: "nonfoil")

  def spare(entry, quantity: 1) = create(:lot, account:, entry:, quantity:, finish: "nonfoil", location: place)

  # Rows with every button in Considering, a long last action and cuts place in the bar, and enough rows to scroll.
  def fill_deck
    long = printing(longest("Lanternwarden"))
    own("main", long, quantity: 2)
    create(:deck_proxy, zone: deck.zone("main"), account:, entry: long, finish: "nonfoil", quantity: 1)
    spare(long)
    own("considering", long)
    ("a".."f").each { own("main", printing("Moor Sentinel #{it}")) }
    own("sideboard", printing("Fen Lantern"))
    Deck::BuildSitting.choose!(account:, user:, deck:, location: place)
    cut_one(long)
  end

  def cut_one(entry)
    gone = own("considering", printing(longest("Barrowwight")))
    Deck::Build::Cut.new(account:, user:, deck:, zone: deck.zone("considering"), entry: gone.entry,
      shown: { owned: "1", borrowed: "0", proxy: "0", cuts: place.id.to_s }).call!
    entry
  end

  # Loads the build page at exactly +width+, its scrollbar taken away, and yields inside the frame.
  def at(width, path, height: 740, ready: ".c-build")
    open_in_narrow_frame(path, width:, ready:, height:)
    within_narrow_frame do
      page.execute_script("document.documentElement.style.scrollbarWidth = 'none'")
      expect(evaluate("return document.documentElement.clientWidth")).to eq(width)
      yield
    end
  end

  # The elements that match and are drawn, each with its box, the words on show and whether they fit inside it. An element
  # inside one that cuts its line with an ellipsis is that one's to fit, so it is left out.
  def drawn(selector)
    evaluate(<<~JS)
      const words = (node) => node.nodeType === 3 ? node.textContent :
        node.classList.contains("c-sr") || getComputedStyle(node).display === "none" ? "" : [ ...node.childNodes ].map(words).join("")
      const cut = (el) => !!el.parentElement.closest(".c-lastaction__text, .c-cuts:not(.c-build__headcuts)")
      return [ ...document.querySelectorAll(#{selector.to_json}) ].filter((el) => el.checkVisibility() && !cut(el)).map((el) => {
        const box = el.getBoundingClientRect()
        return { words: words(el).replace(/\\s+/g, " ").trim(), left: box.left, right: box.right, width: box.width, height: box.height,
          clipped: el.scrollWidth > el.clientWidth || el.scrollHeight > el.clientHeight }
      })
    JS
  end

  def past_the_edge(selector, width) = drawn(selector).select { it["left"] < -0.5 || it["right"] > width + 0.5 }.map { it["words"] }

  before do
    system_sign_in_as(user)
  end

  it "overflows nowhere at 360px and at a wide width, in both themes", :aggregate_failures do
    fill_deck
    [ 360, 1280 ].product([ "light", "dark" ], [ "main", "considering" ]).each do |width, name, zone|
      at(width, deck_build_path(deck, zone:)) do
        theme(name)
        expect(page).to have_css(".c-lastaction__text")
        expect(page_fits_sideways?).to be(true), "#{width} #{name} #{zone} scrolls sideways"
        expect(past_the_edge("header *:not(.c-sr):not(.c-menu__list *), main *:not(.c-sr), .c-buildbar *:not(.c-sr)", width)).to eq([])
      end
    end
  end

  it "keeps every button at least 44px high and wide at 360px and fully worded", :aggregate_failures do
    fill_deck
    own("considering", printing("Briar Oath"), of: commander_deck)
    words = []
    [ deck_build_path(deck, zone: "considering"), deck_build_path(deck), deck_build_path(commander_deck, zone: "considering") ].each do |path|
      at(360, path) do
        buttons = drawn(".c-appbar .c-btn, .c-main .c-btn, .c-main button, .c-buildbar .c-btn, .c-zonetabs a")
        words.concat(buttons.map { it["words"] })
        expect(buttons.reject { it["width"] >= 43.5 && it["height"] >= 43.5 }.map { it["words"] }).to eq([])
        expect(buttons.select { it["clipped"] || it["left"] < 0 || it["right"] > 360 }.map { it["words"] }).to eq([])
      end
    end
    expect(words).to include("Move to Sideboard", "Move to Commander", "Cut", "+", "−", "Change", "Undo", "Done")
  end

  it "keeps a Considering row's two move buttons together, at the end of their line", :aggregate_failures do
    own("considering", printing("Briar Oath"))
    [ 360, 1280 ].each do |width|
      at(width, deck_build_path(deck, zone: "considering")) do
        first, second = drawn(".c-buildrow__move")
        expect(box(".c-buildrow__moves .c-buildrow__move")["top"]).to be_within(0.5).of(box(".c-buildrow__moves > form:last-child > button")["top"])
        expect(second["left"] - first["right"]).to be_within(0.5).of(8)
        expect(second["right"]).to be_within(0.5).of(box(".c-buildrow__actions")["right"])
      end
    end
  end

  describe "keyboard focus" do
    def press_tab(back: false)
      keys = page.driver.browser.action
      keys.key_down(:shift) if back
      keys.send_keys(:tab)
      keys.key_up(:shift) if back
      keys.perform
    end

    # The focused control, whether it is inside the screen, and which stuck parts lie over any of it.
    def focused
      evaluate(<<~JS)
        const at = document.activeElement.getBoundingClientRect()
        const covering = [ "header.c-appbar", ".c-build__side", ".c-buildbar", ".c-tabbar" ].filter((part) => {
          const el = document.querySelector(part)
          if (!el?.checkVisibility()) return false
          const box = el.getBoundingClientRect()
          return at.left < box.right && at.right > box.left && at.top < box.bottom - 0.5 && at.bottom > box.top + 0.5
        })
        return { name: document.activeElement.textContent.trim(), inZones: !!document.activeElement.closest(".c-build__zones"),
          covering, onScreen: at.top >= -0.5 && at.bottom <= window.innerHeight + 0.5 }
      JS
    end

    def walk(back: false)
      found = []
      80.times do
        press_tab(back:)
        here = focused
        break unless here["inZones"]

        found << here
      end
      found
    end

    def hidden(found) = found.reject { it["covering"].empty? && it["onScreen"] }.map { it.values_at("name", "covering", "onScreen") }

    it "never leaves a focused control under the count block or the foot bar", :aggregate_failures do
      fill_deck
      [ [ 360, 640 ], [ 1280, 700 ] ].each do |width, height|
        at(width, deck_build_path(deck), height:) do
          evaluate("const links = document.querySelectorAll('.c-build__zones a, .c-build__zones button'); links[0].focus()")
          forward = walk
          evaluate("const links = document.querySelectorAll('.c-build__zones a, .c-build__zones button'); [ ...links ].filter((el) => el.checkVisibility()).at(-1).focus()")
          backward = walk(back: true)
          expect([ forward.size, backward.size ]).to all(be > 10)
          expect(hidden(forward)).to eq([])
          expect(hidden(backward)).to eq([])
        end
      end
    end

    # Focus is put on this sentence by script, when the last row leaves its zone.
    it "scrolls a zone's empty sentence clear of the count block when focus is put on it", :aggregate_failures do
      own("sideboard", printing("Fen Lantern"))
      ("a".."h").each { own("main", printing("Moor Sentinel #{it}")) }
      at(360, deck_build_path(deck, zone: "considering"), height: 640) do
        page.execute_script("document.body.style.paddingBottom = '900px'; window.scrollTo(0, document.querySelector('.is-current .c-zone__empty').getBoundingClientRect().top - 60)")
        expect(box(".is-current .c-zone__empty")["top"]).to be < box(".c-build__side")["bottom"]
        page.execute_script("document.querySelector('.is-current .c-zone__empty').focus()")
        expect(hidden([ focused ])).to eq([])
      end
    end
  end

  it "shows columns with the panel from 992px and no tabs", :aggregate_failures do
    fill_deck
    at(1280, deck_build_path(deck)) do
      expect(page).to have_no_css(".c-zonetabs")
      zones = drawn(".c-buildzone")
      expect(zones.size).to eq(3)
      expect(zones.map { it["left"] }.uniq.size).to be > 1
      expect(box(".c-build__shape")["left"]).to be >= zones.map { it["right"] }.max
      expect(page).to have_no_css(".c-build--bare")
    end
    at(360, deck_build_path(deck)) do
      expect(page).to have_css(".c-zonetabs a", count: 3)
      expect(drawn(".c-buildzone").size).to eq(1)
    end
  end

  it "draws c-build--bare without a shape", :aggregate_failures, :other_collecting do
    other = create(:deck, account:, name: "Other deck", pair: "other/standard")

    at(1280, deck_build_path(other)) do
      expect(page).to have_css(".c-build.c-build--bare")
      expect(page).to have_no_css(".c-build__shape, .c-curve")
      expect(box(".c-buildsum")["left"]).to be >= drawn(".c-buildzone").map { it["right"] }.max
      expect(page_fits_sideways?).to be(true)
    end
  end

  it "keeps the deck page's and the check page's four head actions inside 360px", :aggregate_failures do
    own("main", printing("Fen Lantern"))
    [ deck_path(deck), deck_check_path(deck) ].product([ "light", "dark" ]).each do |path, name|
      at(360, path, ready: ".c-item__actions") do
        theme(name)
        actions = drawn(".c-item__actions > .c-btn, .c-item__actions > details > summary")
        expect(actions.map { it["words"] }).to eq([ "Build", "Edit deck", "Check deck", "" ])
        expect(evaluate("return new Set([ ...document.querySelector('.c-item__actions').querySelectorAll('.c-btn') ].map((el) => el.getBoundingClientRect().top)).size")).to eq(1)
        expect(past_the_edge(".c-item__actions > *", 360)).to eq([])
        expect(page_fits_sideways?).to be(true)
      end
    end
  end
end

require "rails_helper"

# Spec 110 Stories 3 and 4 and AC-1.4, AC-5.2, AC-5.3 and AC-6.3: the Wishlist page, editing and removing a wish, tenancy and
# the ways to the list.
RSpec.describe "Wishes", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }

  def image = "https://cards.scryfall.io/normal/front/a.jpg"
  def html = Nokogiri::HTML5(response.body)
  def rows = html.css("ul.c-wishlist li.c-wish")
  def names = rows.map { it.at_css(".c-wish__name").text.squish }
  def lines(row) = row.css(".c-wish__body > *, .c-wish__prices > *").map { it.text.squish }
  def notice = html.at_css("#status")&.text.to_s.squish
  def field(name) = html.at_css("[name='wish[#{name}]']")
  def checked_printing = html.at_css("input[name='wish[printing]'][checked]")&.[]("value")
  def chosen_finish = html.at_css("select[name='wish[finish]'] option[selected]")&.[]("value").to_s
  def stored = account.wishes.order(:id).map(&:attributes)

  def card(name) = create(:catalog_identity, name:)

  def printing(identity, code: "c21", number: "263", finishes: %w[nonfoil foil], **attributes)
    set = Catalog::Set.find_by(code:) || create(:catalog_set, code:)
    entry = create(:catalog_entry, identity:, set:, number:, image_url: image, **attributes)
    create(:mtg_printing, entry:, finishes:).entry
  end

  def wish(entry: nil, identity: nil, of: account, **attributes)
    create(:wish, account: of, identity: entry&.identity || identity, entry:, **attributes)
  end

  # A PATCH as the edit form sends it: the printing the form names goes in the address, the Printing radio's value
  # (+choice+) in the fields.
  def save(wish, printing: nil, return_to: nil, choice: nil, **fields)
    patch wish_path(wish, printing: printing&.external_key, return_to:), params: { wish: { printing: choice, **fields }.compact }
  end

  context "when signed in" do
    before { sign_in_as(user) }

    describe "the list" do
      let(:sol) { printing(card("Sol Ring")) }
      let(:bolt) { printing(card("Lightning Bolt"), code: "m10", number: "146") }

      it "lists wishes with the head count, filter, sort and rows", :aggregate_failures do # AC-3.1
        wish(entry: sol, finish: "foil", max_price_cents: 400, note: "for the cube")
        wish(identity: bolt.identity, quantity: 2)
        Lot.add!(account:, entry: bolt)

        get wishes_path

        expect(response).to have_http_status(:ok)
        expect(html.at_css("main.c-main.c-page.c-wishes h1").text).to eq("Wishlist")
        expect(html.at_css(".c-pagehead__stats").text).to eq("2 cards")
        expect(html.at_css("form.c-filterbar[action='#{wishes_path}'][method=get] input[type=search][name=q][aria-label='Filter by name']")).to be_present
        expect(html.css("select[name=sort] option").map { [ it.text, it["value"] ] })
          .to eq([ %w[Name name], [ "Market price", "market" ], %w[Newest newest] ])
        expect(html.at_css(".c-filterbar input[type=submit]")["value"]).to eq("Filter")
        expect(rows.map { lines(it) }).to eq([
          [ "Lightning Bolt", "Any printing · Any finish", "Want 2 · You own 1", "No market price" ],
          [ "Sol Ring", "C21 · 263 · Foil", "Want 1 · You own 0", "Note: for the cube", "No market price", "You'd pay $4.00" ] ])
        expect(html.at_css(".c-badge")).to be_nil # nothing to compare: no refresh has finished
      end

      it "links each thumbnail and name to the shown printing, and names the menu for the row", :aggregate_failures do
        wish(entry: sol, finish: "foil")

        get wishes_path(sort: "newest")

        row = rows.first
        thumbnail = row.at_css("a.c-wish__image[tabindex='-1'][aria-hidden=true]")
        expect(thumbnail["href"]).to eq(catalog_entry_path(sol))
        expect(thumbnail.at_css("img[alt='']")["src"]).to eq(image)
        expect(row.at_css("a.c-wish__name")["href"]).to eq(catalog_entry_path(sol))
        expect(row.at_css("details.c-wish__menu summary")["aria-label"]).to eq("Actions for Sol Ring, C21 · 263 · Foil")
        back = wishes_path(sort: "newest")
        expect(row.css(".c-menu__list a").map { [ it.text, it["href"] ] }).to eq([
          [ "Got it", new_wish_acquisition_path(account.wishes.first, return_to: back) ], # spec 117 AC-1.10
          [ "Edit", edit_wish_path(account.wishes.first, printing: sol.external_key, return_to: back) ],
          [ "Remove", new_wish_removal_path(account.wishes.first, return_to: back) ] ])
        expect(row.at_css(".c-menu__item--danger").text).to eq("Remove")
      end

      it "counts one card for one wish" do
        wish(identity: card("Sol Ring"), quantity: 4)

        get wishes_path

        expect(html.at_css(".c-pagehead__stats").text).to eq("1 card")
      end

      it "shows the empty list without a filter bar, and a filter with no match with it", :aggregate_failures do # AC-3.3
        get wishes_path
        expect(html.at_css(".c-pagehead__stats").text).to eq("0 cards")
        expect(html.at_css("p.c-empty").text.squish).to eq("Your wishlist lists the cards you want. Search for a card and choose Add to wishlist. Search cards")
        expect(html.at_css("p.c-empty a")["href"]).to eq(catalog_entries_path)
        expect(html.at_css(".c-filterbar")).to be_nil

        wish(identity: card("Sol Ring"))
        get wishes_path(q: "zzz")
        expect(html.at_css(".c-filterbar input[name=q]")["value"]).to eq("zzz")
        expect(html.at_css("p.c-empty").text).to eq('No cards match "zzz". Check the spelling or try part of the name.')
        expect([ rows.size, html.at_css(".c-pagehead__stats").text ]).to eq([ 0, "1 card" ])
      end

      it "keeps filter and sort in the address and the pager", :aggregate_failures do # AC-3.4, AC-3.5
        121.times { |n| wish(identity: card(format("Card %03d", n))) }

        get wishes_path(q: "Card", sort: "newest")

        expect(rows.size).to eq(120)
        expect(names.first).to eq("Card 120")
        expect(html.at_css("input[name=q]")["value"]).to eq("Card")
        expect(html.at_css("select[name=sort] option[selected]")["value"]).to eq("newest")
        expect(html.at_css(".c-pager__position").text).to eq("Page 1 of 2")
        expect(html.at_css(".c-pager a[rel=next]")["href"]).to eq(wishes_path(page: 2, q: "Card", sort: "newest"))
        expect(html.at_css("meta[name=turbo-cache-control]")["content"]).to eq("no-cache")
      end

      it "draws an empty slot and an unlinked name with no printing", :aggregate_failures do # AC-3.7
        record = wish(identity: card("Nothing Printed"))

        get wishes_path

        expect(response).to have_http_status(:ok)
        expect(rows.first.at_css("span.c-wish__image[aria-hidden=true]").children).to be_empty
        expect(rows.first.at_css("span.c-wish__name").text).to eq("Nothing Printed")
        expect(rows.first.at_css("a.c-wish__name, a.c-wish__image")).to be_nil
        expect(rows.first.css(".c-menu__list a")[1]["href"]).to eq(edit_wish_path(record, return_to: wishes_path))

        get edit_wish_path(record)
        expect(html.css("input[name='wish[printing]']")).to be_empty
        expect(html.at_css("form.c-form .c-field__value").text).to eq("Any printing")
      end

      it "draws an empty slot for a printing with no image, its name still a link", :aggregate_failures do # AC-3.7
        blank = printing(card("No Picture"), image_url: nil)
        wish(entry: blank)

        get wishes_path

        expect(rows.first.at_css("span.c-wish__image[aria-hidden=true]").children).to be_empty
        expect(rows.first.at_css("a.c-wish__image, img")).to be_nil
        expect(rows.first.at_css("a.c-wish__name")["href"]).to eq(catalog_entry_path(blank))
      end

      it "never tags an any-printing row Retired, and offers no printing to name", :aggregate_failures do
        gone = printing(card("Old Card"), retired_at: 1.day.ago)
        record = wish(identity: gone.identity)

        get wishes_path
        expect(rows.first.at_css("a.c-wish__name")["href"]).to eq(catalog_entry_path(gone))
        expect(rows.first.text).not_to include("Retired")
        expect(rows.first.css(".c-menu__list a")[1]["href"]).to eq(edit_wish_path(record, return_to: wishes_path))

        get edit_wish_path(record)
        expect(html.css("input[name='wish[printing]']")).to be_empty
      end

      it "tags a retired printing wish and keeps it editable", :aggregate_failures do # AC-6.3
        sol.update!(retired_at: 1.day.ago)
        record = wish(entry: sol, finish: "foil")

        get wishes_path
        expect(rows.first.at_css(".c-wish__printing").text.squish).to eq("C21 · 263 · Retired · Foil")
        expect(rows.first.at_css(".c-wish__printing .c-tag").text).to eq("Retired")

        get edit_wish_path(record, printing: sol.external_key)
        expect([ response.status, checked_printing, chosen_finish ]).to eq([ 200, "this", "foil" ])

        save(record, printing: sol, quantity: "3", finish: "foil", price: "2.50", note: "still")
        expect(response).to have_http_status(:see_other)
        expect([ record.reload.entry, record.finish, record.quantity, record.max_price_cents, record.note ]).to eq([ sol, "foil", 3, 250, "still" ])
      end

      it "renders in the same number of queries with one and ten of each kind", :aggregate_failures do # AC-3.6
        number = 0
        one_of_each = lambda do
          wish(identity: printing(card("Any"), number: (number += 1).to_s).identity)
          wish(identity: printing(card("Any foil"), number: (number += 1).to_s).identity, finish: "foil")
          wish(entry: printing(card("Named"), number: (number += 1).to_s), max_price_cents: 100, note: "n")
          Lot.add!(account:, entry: wish(entry: printing(card("Named foil"), number: (number += 1).to_s), finish: "foil").entry)
        end
        one_of_each.call
        get wishes_path # warm: the first request loads schema
        few = count_queries { get wishes_path }

        9.times { one_of_each.call }

        expect(count_queries { get wishes_path }).to eq(few)
        expect(rows.size).to eq(40)
      end

      it "escapes a note and a card name with markup in the row, the confirmation and the notice", :aggregate_failures do
        record = wish(identity: card("<b>Bold</b> & Co"), note: "<script>x()</script>")

        get wishes_path
        expect(response.body).not_to include("<script>x()", "<b>Bold")
        expect(rows.first.at_css(".c-wish__note").text).to eq("Note: <script>x()</script>")

        get new_wish_removal_path(record)
        expect(response.body).not_to include("<b>Bold")
        expect(html.at_css(".c-confirm h1").text).to eq("Remove <b>Bold</b> & Co from your wishlist?")

        delete wish_path(record)
        follow_redirect!
        expect(response.body).not_to include("<b>Bold")
        expect(notice).to eq("Removed <b>Bold</b> & Co from your wishlist.")
      end
    end

    describe "the market price (spec 124)" do
      let(:sol) { printing(card("Sol Ring")) }

      around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

      def nov12 = Date.new(2026, 11, 12)
      def source_line = "TCGplayer market price via Scryfall · as of Nov 12"
      def notes = html.css("p.c-price__note").map { it.text.squish }
      def price_lines(row) = row.css(".c-wish__prices > *").map { it.text.squish }
      # Signing in over a session keeps the first one, so another collector signs in only after this one signs out.
      def switch_to(collector)
        delete session_path
        sign_in_as(collector)
      end

      def listed_prices = rows.to_h { [ it.at_css(".c-wish__name").text.squish, price_lines(it) ] }
      def tagged = rows.select { it.at_css(".c-wish__prices .c-badge") }.map { it.at_css(".c-wish__name").text.squish }

      def priced(name, cents, limit: nil, finish: "foil", currency: "USD", number: "263")
        entry = printing(card(name), number:)
        seed_market_price(entry, cents, finish:, currency:)
        wish(entry:, finish:, max_price_cents: limit)
      end

      it "shows the price beside what you'd pay, tagged", :aggregate_failures do # AC-1.1, AC-1.2
        priced("Sol Ring", 310, limit: 400)
        priced("Shock", 310, limit: 200)
        priced("Opt", 310, limit: 310)
        finish_price_run(on: nov12)

        get wishes_path

        expect(listed_prices).to eq(
          "Opt" => [ "Market $3.10", "You'd pay $3.10", "At or under your price" ],
          "Shock" => [ "Market $3.10", "You'd pay $2.00" ],
          "Sol Ring" => [ "Market $3.10", "You'd pay $4.00", "At or under your price" ])
        row = rows.last
        expect(row.at_css(".c-wish__prices .c-wish__market .is-data").text).to eq("$3.10")
        expect(row.at_css(".c-wish__prices .c-wish__pay .is-data").text).to eq("$4.00")
        expect(row.at_css("span.c-badge.c-badge--success svg[aria-hidden=true]")).to be_present
      end

      it "shows each account only its own tags", :aggregate_failures do # AC-1.13
        entry = printing(card("Sol Ring"))
        seed_market_price(entry, 310, finish: "foil")
        finish_price_run(on: nov12)
        other = create(:user)
        wish(entry:, finish: "foil", max_price_cents: 400)
        wish(entry:, finish: "foil", max_price_cents: 200, of: other.account)

        get wishes_path
        expect(listed_prices).to eq("Sol Ring" => [ "Market $3.10", "You'd pay $4.00", "At or under your price" ])

        switch_to(other)
        get wishes_path
        expect(listed_prices).to eq("Sol Ring" => [ "Market $3.10", "You'd pay $2.00" ])
      end

      # Cards of three states: two searchable printings priced beside a retired, cheaper one; no price; and a price only for
      # the English twin of a Japanese printing.
      def wishes_of_each_state
        bolt = card("Lightning Bolt")
        { "1" => 200, "2" => 142 }.each { |number, cents| seed_market_price(printing(bolt, number:), cents) }
        seed_market_price(printing(bolt, number: "3", retired_at: 1.day.ago), 10)
        wish(identity: bolt)
        unpriced_wishes
        twin_wishes
      end

      def unpriced_wishes
        unpriced = printing(card("Unpriced"), number: "4")
        seed_market_price(unpriced, 0)
        wish(entry: unpriced, finish: "nonfoil", max_price_cents: 100)
        wish(identity: card("Nothing Printed"))
      end

      def twin_wishes
        twin = card("Twin Card")
        seed_market_price(printing(twin, number: "5"), 250)
        wish(entry: printing(twin, number: "5", language: "ja"), finish: "nonfoil")
        wish(identity: twin)
      end

      it "says from, No market price and English printing", :aggregate_failures do # AC-1.3, AC-1.6, AC-1.7
        wishes_of_each_state
        finish_price_run(on: nov12)

        get wishes_path

        by_line = rows.to_h { [ "#{it.at_css('.c-wish__name').text.squish}, #{it.at_css('.c-wish__printing').text.squish}", price_lines(it) ] }
        expect(by_line).to eq(
          "Lightning Bolt, Any printing · Any finish" => [ "Market from $1.42" ],
          "Nothing Printed, Any printing · Any finish" => [ "No market price" ],
          "Twin Card, Any printing · Any finish" => [ "Market from $2.50" ],
          "Twin Card, C21 · 5 · Nonfoil" => [ "Market $2.50 English printing" ],
          "Unpriced, C21 · 4 · Nonfoil" => [ "No market price", "You'd pay $1.00" ])
        expect(html.css(".c-wish__market .c-price__tag").map(&:text)).to eq([ "English printing" ])
        expect(html.css(".c-wish__market.is-muted").map(&:text)).to eq([ "No market price" ] * 2)
        expect(html.at_css(".c-badge")).to be_nil
      end

      it "writes another currency with its code and no tag, and says so in the note", :aggregate_failures do # AC-1.8
        priced("Sol Ring", 142, limit: 300)
        finish_price_run(on: nov12)
        account.update!(currency: "GBP")

        get wishes_path

        expect(listed_prices).to eq("Sol Ring" => [ "Market $1.42 USD", "You'd pay £3.00" ])
        expect(notes).to eq([ source_line, "Shown in US dollars; not converted to GBP." ])
      end

      it "tags a euro price against a euro limit", :aggregate_failures do # AC-1.8
        priced("Sol Ring", 130, limit: 200, currency: "EUR")
        finish_price_run(on: nov12)
        account.update!(currency: "EUR")

        get wishes_path

        expect(listed_prices).to eq("Sol Ring" => [ "Market €1.30", "You'd pay €2.00", "At or under your price" ])
        expect(notes).to eq([ "Cardmarket price via Scryfall · as of Nov 12" ])
      end

      it "writes one note under the list", :aggregate_failures do # AC-1.9
        priced("Sol Ring", 310)
        priced("Shock", 100)
        finish_price_run(on: nov12)

        get wishes_path

        expect(notes).to eq([ source_line ])
        expect(html.at_css("ul.c-wishlist ~ p.c-price__note a[rel=noopener]").text).to eq("Scryfall")
      end

      it "says prices aren't loaded, or that no row has one", :aggregate_failures do # AC-1.10
        wish(entry: sol, finish: "foil")

        get wishes_path
        expect(listed_prices).to eq("Sol Ring" => [ "No market price" ])
        expect(notes).to eq([ "Market prices haven't been loaded yet." ])

        finish_price_run(on: nov12)
        get wishes_path
        expect(listed_prices).to eq("Sol Ring" => [ "No market price" ])
        expect(notes).to eq([ "No market price for the rows on this page." ])
      end

      it "shows no market line, tag or note for a type with no source", :aggregate_failures do # AC-1.11
        priced("Sol Ring", 310, limit: 400)
        wish(entry: printing(card("Shock"), number: "9"))
        finish_price_run(on: nov12)
        unregister_price_source

        get wishes_path

        expect(listed_prices).to eq("Shock" => [], "Sol Ring" => [ "You'd pay $4.00" ])
        expect(rows.first.at_css(".c-wish__prices")).to be_nil
        expect(html.at_css(".c-wish__market, .c-badge, p.c-price__note")).to be_nil
      end

      it "shows no note on an empty list or a filter that matches nothing", :aggregate_failures do # AC-1.12
        finish_price_run(on: nov12)

        get wishes_path
        expect(notes).to be_empty

        priced("Sol Ring", 310)
        get wishes_path(q: "zzz")
        expect(notes).to be_empty
      end

      in_both_hosted_modes do
        it "shows the same prices and tags to each role", :aggregate_failures do # AC-1.14
          entry = printing(card("Sol Ring"))
          seed_market_price(entry, 310, finish: "foil")
          finish_price_run(on: nov12)

          [ create(:user), create(:admin) ].each do |collector|
            wish(entry:, finish: "foil", max_price_cents: 400, of: collector.account)
            switch_to(collector)

            get wishes_path

            expect(listed_prices).to eq("Sol Ring" => [ "Market $3.10", "You'd pay $4.00", "At or under your price" ])
            expect(tagged).to eq([ "Sol Ring" ])
          end
        end
      end

      it "shows a retired printing's price beside Retired", :aggregate_failures do # AC-1.15
        priced("Sol Ring", 310)
        gone = printing(card("Shock"), number: "9")
        wish(entry: gone, finish: "foil")
        Catalog::Entry.where(identity: account.wishes.map(&:identity)).update_all(retired_at: 1.day.ago)
        finish_price_run(on: nov12)

        get wishes_path

        expect(rows.map { it.at_css(".c-wish__printing .c-tag")&.text }).to eq(%w[Retired Retired])
        expect(listed_prices).to eq("Shock" => [ "No market price" ], "Sol Ring" => [ "Market $3.10" ])
      end
    end

    describe "sorting by market price (spec 124)" do
      around { |example| travel_to(Time.utc(2026, 12, 23, 12)) { example.run } }

      def nov12 = Date.new(2026, 11, 12)
      def notes = html.css("p.c-price__note").map { it.text.squish }
      def chosen_sort = html.at_css("select[name=sort] option[selected]")["value"]

      def priced(name, cents)
        entry = printing(card(name))
        seed_market_price(entry, cents, finish: "foil")
        wish(entry:, finish: "foil")
      end

      # Named so that the Name order differs from the price order.
      def three_wishes
        priced("Alpha", 500)
        wish(identity: card("Beta"))
        priced("Gamma", 100)
        finish_price_run(on: nov12)
      end

      it "orders cheapest first with unpriced last, and keeps the choice", :aggregate_failures do # AC-2.1
        three_wishes

        get wishes_path(sort: "market")

        expect(names).to eq(%w[Gamma Alpha Beta])
        expect(chosen_sort).to eq("market")
      end

      it "reads any other sort as name", :aggregate_failures do # AC-2.4
        three_wishes

        get wishes_path(sort: "price")

        expect(names).to eq(%w[Alpha Beta Gamma])
        expect(chosen_sort).to eq("name")
      end

      it "pages the sorted list and keeps the sort", :aggregate_failures do # AC-2.3
        priced("Card 120", 100)
        priced("Card 000", 500)
        (1..119).each { wish(identity: card(format("Card %03d", it))) }
        finish_price_run(on: nov12)

        get wishes_path(q: "Card", sort: "market")
        expect([ rows.size, *names.first(3) ]).to eq([ 120, "Card 120", "Card 000", "Card 001" ])
        expect(html.at_css(".c-pager a[rel=next]")["href"]).to eq(wishes_path(page: 2, q: "Card", sort: "market"))

        get wishes_path(page: 2, q: "Card", sort: "market")
        expect(names).to eq([ "Card 119" ])
        expect(html.at_css(".c-pager a[rel=prev]")["href"]).to eq(wishes_path(page: 1, q: "Card", sort: "market"))
      end

      it "returns to the sorted list after an edit, a removal and Got it", :aggregate_failures do # AC-2.5
        three_wishes
        first = priced("Delta", 50)
        back = wishes_path(sort: "market")

        get back
        expect(rows.first.css(".c-menu__list a").map { it["href"] }).to eq([
          new_wish_acquisition_path(first, return_to: back),
          edit_wish_path(first, printing: first.entry.external_key, return_to: back),
          new_wish_removal_path(first, return_to: back) ])

        save(first, printing: first.entry, return_to: back, quantity: "2")
        follow_redirect!
        expect(names).to eq(%w[Delta Gamma Alpha Beta])

        delete wish_path(first, return_to: back)
        follow_redirect!
        expect(names).to eq(%w[Gamma Alpha Beta])
      end

      it "keeps the name order over the limit, says why and still prices each row", :aggregate_failures do # AC-2.6
        stub_const("Wish::List::PRICE_SORT_LIMIT", 2)
        priced("Card A", 500)
        priced("Card B", 300)
        priced("Other", 100)
        finish_price_run(on: nov12)

        get wishes_path(sort: "market")
        expect(names).to eq([ "Card A", "Card B", "Other" ])
        expect(chosen_sort).to eq("market")
        expect(html.at_css(".c-collection > p.c-price__note + ul.c-wishlist")).to be_present
        expect(notes).to eq([ "Sorting by market price works for up to 2 wishes. Filter by name to sort these.",
                              "TCGplayer market price via Scryfall · as of Nov 12" ])
        expect(rows.map { it.at_css(".c-wish__market").text.squish }).to eq([ "Market $5.00", "Market $3.00", "Market $1.00" ])

        get wishes_path(q: "Card", sort: "market")
        expect(names).to eq([ "Card B", "Card A" ])
        expect(notes).to eq([ "TCGplayer market price via Scryfall · as of Nov 12" ])
      end

      it "builds the note from the page shown", :aggregate_failures do # AC-1.10
        stub_const("Wish::List::PER_PAGE", 1)
        wish(identity: card("Alpha"))
        priced("Beta", 500)
        finish_price_run(on: nov12)

        get wishes_path(sort: "market", page: 2)

        expect(names).to eq([ "Alpha" ]) # the name order would put the priced card here
        expect(notes).to eq([ "No market price for the rows on this page." ])
      end
    end

    describe "editing" do
      let(:sol) { printing(card("Sol Ring")) }

      def list = wishes_path(q: "sol", sort: "newest")

      it "opens the form on the wish's values", :aggregate_failures do # AC-4.1
        record = wish(entry: sol, finish: "foil", quantity: 2, max_price_cents: 400, note: "cube")

        get edit_wish_path(record, printing: sol.external_key, return_to: list)

        expect(response).to have_http_status(:ok)
        expect(html.at_css("main.c-main.c-page.c-wishes h1").text).to eq("Edit your wish for Sol Ring")
        expect(html.at_css("form.c-form")["action"]).to eq(wish_path(record, printing: sol.external_key, return_to: list))
        expect(html.css("fieldset.c-choices label.c-check").map { it.text.squish }).to eq([ "Any printing", "This printing, C21 · 263" ])
        expect([ checked_printing, chosen_finish, field("quantity")["value"], field("price")["value"], field("note")["value"] ])
          .to eq([ "this", "foil", "2", "4.00", "cube" ])
        expect(html.css("select[name='wish[finish]'] option").map(&:text)).to eq([ "Any finish", "Nonfoil", "Foil" ])
        expect(html.at_css("label[for=wish_price]").text).to eq("Price you'd pay (USD)")
        expect(html.at_css("#wish_price-hint").text).to eq("The most you would pay for one copy. Optional.")
        expect(html.at_css("input[type=submit]")["value"]).to eq("Save")
        expect(html.css("form.c-form .c-form__actions a, .c-appbar__back").map { it["href"] }.uniq).to eq([ list ])
      end

      it "edits and returns to the same list", :aggregate_failures do # AC-4.1
        record = wish(entry: sol, finish: "foil", quantity: 2, max_price_cents: 400, note: "cube")

        save(record, printing: sol, return_to: list, finish: "nonfoil", quantity: "5", price: "1.25", note: "trade")

        expect(response).to have_http_status(:see_other).and redirect_to(list)
        follow_redirect!
        expect(notice).to eq("Saved your wish for Sol Ring.")
        expect([ record.reload.finish, record.quantity, record.max_price_cents, record.note ]).to eq([ "nonfoil", 5, 125, "trade" ])
      end

      it "names the shown printing for an any-printing wish, with any printing chosen", :aggregate_failures do
        record = wish(identity: sol.identity)

        get edit_wish_path(record)

        expect(checked_printing).to eq("any")
        expect(html.css("fieldset.c-choices label.c-check").map { it.text.squish }).to eq([ "Any printing", "This printing, C21 · 263" ])
        expect(html.at_css("form.c-form")["action"]).to eq(wish_path(record, printing: sol.external_key, return_to: wishes_path))
      end

      it "keeps the stored printing and finish when the form sends no such field" do
        record = wish(entry: sol, finish: "foil")

        save(record, printing: sol, quantity: "2")

        expect([ record.reload.entry, record.finish, record.quantity ]).to eq([ sol, "foil", 2 ])
      end

      it "merges an edit", :aggregate_failures do # AC-4.2
        kept = wish(identity: sol.identity)
        edited = wish(entry: sol, quantity: 2)

        save(edited, printing: sol, choice: "any", quantity: "2", finish: "", price: "", note: "")

        expect(response).to redirect_to(wishes_path)
        follow_redirect!
        expect(notice).to eq("You now want 3.")
        expect(account.wishes.map { [ it.id, it.quantity ] }).to eq([ [ kept.id, 3 ] ])
      end

      it "merges a moved printing wish on edit", :aggregate_failures do # AC-4.6
        moved = wish(entry: sol, finish: "foil", quantity: 2)
        other_card = card("Sol Talisman")
        sol.update!(identity: other_card)
        any = wish(identity: other_card, finish: "foil")

        get edit_wish_path(any, printing: sol.external_key)
        expect(response).to have_http_status(:ok)
        save(any, printing: sol, choice: "this", quantity: "1", finish: "foil")

        follow_redirect!
        expect(notice).to eq("You now want 3.")
        expect(account.wishes.map { [ it.id, it.quantity, it.identity, it.entry ] }).to eq([ [ moved.id, 3, other_card, sol ] ])
      end

      it "names the new card when a moved printing wish is edited to any printing" do # AC-4.6
        record = wish(entry: sol)
        other_card = card("Sol Talisman")
        sol.update!(identity: other_card)

        save(record, printing: sol, choice: "any", quantity: "1")

        expect([ record.reload.identity, record.entry ]).to eq([ other_card, nil ])
      end

      it "clears a blanked price and note" do # AC-4.5
        record = wish(entry: sol, max_price_cents: 400, note: "cube")

        save(record, printing: sol, choice: "this", quantity: "1", price: "", note: "")

        expect([ record.reload.max_price_cents, record.note ]).to eq([ nil, nil ])
      end

      it "answers 404 for a printing of another card", :aggregate_failures do
        record = wish(entry: sol, quantity: 2)
        other = printing(card("Shock"), code: "m10", number: "1")
        retired = printing(sol.identity, code: "lea", number: "2", retired_at: 1.day.ago)
        token = printing(sol.identity, code: "tc21", number: "3", kind: "token")
        before = stored

        [ other.external_key, retired.external_key, token.external_key, "nothing", "" ].each do |key|
          get edit_wish_path(record, printing: key)
          expect(response).to have_http_status(:not_found), key.inspect
          patch wish_path(record, printing: key), params: { wish: { printing: "this", quantity: "1" } }
          expect(response).to have_http_status(:not_found), key.inspect
        end
        expect(stored).to eq(before)
      end

      it "ignores fields outside the form's five", :aggregate_failures do
        record = wish(entry: sol)
        theirs = create(:user).account
        other_card = card("Shock")

        patch wish_path(record, printing: sol.external_key),
          params: { wish: { quantity: "2", account_id: theirs.id, catalog_identity_id: other_card.id, catalog_entry_id: "",
                            max_price_cents: "9" }, account_id: theirs.id }

        expect(record.reload.attributes.values_at("account_id", "catalog_identity_id", "catalog_entry_id", "quantity", "max_price_cents"))
          .to eq([ account.id, sol.catalog_identity_id, sol.id, 2, nil ])
      end

      it "ignores a return address on another host", :aggregate_failures do
        record = wish(entry: sol)
        elsewhere = "https://evil.example/wishlist"

        get edit_wish_path(record, return_to: elsewhere)
        expect(html.at_css("form.c-form .c-form__actions a")["href"]).to eq(wishes_path)
        expect(response.body).not_to include("evil.example")

        save(record, printing: sol, return_to: elsewhere, quantity: "2")
        expect(response).to redirect_to(wishes_path)
        delete wish_path(record, return_to: elsewhere)
        expect(response).to redirect_to(wishes_path)
      end
    end

    describe "a refused edit (AC-4.4)" do
      let(:sol) { printing(card("Sol Ring")) }
      let(:flat) { printing(sol.identity, code: "cmd", number: "1", finishes: %w[nonfoil]) }
      let!(:record) { wish(entry: flat, finish: "nonfoil", quantity: 2, note: "cube") }

      def refused(fields)
        before = stored
        save(record, printing: flat, choice: "this", quantity: "2", **fields)
        expect(response).to have_http_status(:unprocessable_content)
        expect(stored).to eq(before)
      end

      def error_of(name)
        control = field(name)
        ids = control["aria-describedby"].to_s.split
        message = html.at_css("#wish_#{name}-error")
        expect(ids).to include(message["id"])
        expect(control.ancestors(".c-field--invalid")).not_to be_empty
        message.text
      end

      it "refuses a finish the printing doesn't come in and keeps what was typed", :aggregate_failures do # AC-1.3
        refused(finish: "foil", note: "typed")

        expect(error_of("finish")).to eq("That printing doesn't come in Foil.")
        expect([ checked_printing, chosen_finish, field("note")["value"] ]).to eq([ "this", "foil", "typed" ])
        expect(html.at_css("h1").text).to eq("Edit your wish for Sol Ring")
      end

      it "refuses a bad quantity", :aggregate_failures do
        refused(quantity: "0")

        expect(error_of("quantity")).to eq("Enter a number from 1 to 9,999.")
        expect(field("quantity")["value"]).to eq("0")
      end

      it "refuses a bad price, the hint listed before the error", :aggregate_failures do
        refused(price: "1.234")

        expect(error_of("price")).to eq("Price must be a non-negative amount with at most two decimal places.")
        expect(field("price")["aria-describedby"]).to eq("wish_price-hint wish_price-error")
        expect(field("price")["value"]).to eq("1.234")
      end

      it "refuses a long note", :aggregate_failures do
        refused(note: "n" * 201)

        expect(error_of("note")).to eq("Note must be at most 200 characters.")
      end

      it "refuses a merge over 9,999 and keeps both", :aggregate_failures do
        wish(identity: sol.identity, finish: "nonfoil", quantity: 9_000)

        refused(choice: "any", quantity: "1000", finish: "nonfoil")

        expect(error_of("quantity")).to eq("A wish can hold at most 9,999. You already want 9,000.")
        expect([ checked_printing, field("quantity")["value"] ]).to eq([ "any", "1000" ])
        expect(html.at_css("h1").text).to eq("Edit your wish for Sol Ring")
      end
    end

    describe "removing" do
      let(:sol) { printing(card("Sol Ring")) }

      it "confirms, then removes", :aggregate_failures do # AC-4.3
        record = wish(entry: sol, finish: "foil", quantity: 1)
        Lot.add!(account:, entry: sol, finish: "foil")
        list = wishes_path(sort: "newest")

        get new_wish_removal_path(record, return_to: list)

        expect(html.at_css("main.c-main.c-page.c-wishes section.c-confirm h1").text).to eq("Remove Sol Ring from your wishlist?")
        expect(html.at_css(".c-confirm p").text.squish).to eq("C21 · 263 · Foil, want 1. This removes the wish. It doesn't change your collection.")
        expect(html.css(".c-confirm a, .c-appbar__back").map { it["href"] }.uniq).to eq([ list ])
        expect(html.at_css(".c-confirm form")["action"]).to eq(wish_path(record, return_to: list))
        expect(html.at_css(".c-confirm form button.c-btn--danger").text).to eq("Remove")
        expect(account.wishes.count).to eq(1)

        delete wish_path(record, return_to: list)

        expect(response).to have_http_status(:see_other).and redirect_to(list)
        follow_redirect!
        expect(notice).to eq("Removed Sol Ring from your wishlist.")
        expect([ account.wishes.count, account.lots.sum(:quantity) ]).to eq([ 0, 1 ])
      end

      it "says any printing and any finish for a wish that names neither" do
        record = wish(identity: sol.identity, quantity: 4)

        get new_wish_removal_path(record)

        expect(html.at_css(".c-confirm p").text.squish).to start_with("Any printing · Any finish, want 4.")
      end
    end

    it "answers 404 for another account's wish on every route", :aggregate_failures do # AC-1.4
      sol = printing(card("Sol Ring"))
      theirs = wish(entry: sol, of: create(:user).account, note: "theirs")
      before = theirs.attributes

      get edit_wish_path(theirs, printing: sol.external_key)
      expect(response).to have_http_status(:not_found)
      get new_wish_removal_path(theirs)
      expect(response).to have_http_status(:not_found)
      patch wish_path(theirs, printing: sol.external_key), params: { wish: { quantity: "9" } }
      expect(response).to have_http_status(:not_found)
      delete wish_path(theirs)
      expect(response).to have_http_status(:not_found)
      expect(theirs.reload.attributes).to eq(before)
      get wishes_path
      expect(response.body).not_to include("theirs", "Sol Ring")
    end

    it "marks Wishlist current on the list only, after Locations, and lists it in More", :aggregate_failures do # AC-5.2, AC-5.3
      record = wish(identity: card("Sol Ring"))

      get wishes_path
      expect(html.css(".c-appbar__nav a").map(&:text)).to eq(%w[Collection Decks Search Scan Locations Wishlist])
      expect(html.css(".c-appbar__nav a[aria-current=page]").map { [ it.text, it["href"] ] }).to eq([ [ "Wishlist", wishes_path ] ])
      expect(html.css(".c-tabbar a").map { it.text.strip }).to eq(%w[Collection Decks Search Scan More])
      expect(html.css(".c-tabbar [aria-current]")).to be_empty

      [ edit_wish_path(record), new_wish_removal_path(record) ].each do |path|
        get path
        expect(html.css(".c-appbar__nav [aria-current], .c-tabbar [aria-current]")).to be_empty, path
        expect(html.at_css("header.c-appbar.c-appbar--detail")).to be_present, path
      end

      get more_path
      expect(html.css(".c-more li a").map(&:text).first(2)).to eq(%w[Locations Wishlist])
      expect(html.at_css(".c-more a[href='#{wishes_path}']")).to be_present
    end
  end

  describe "signed out" do
    let!(:record) { create(:wish, identity: create(:catalog_identity, name: "Hidden")) }

    it "goes to sign in", :aggregate_failures, :public_catalog do
      [ wishes_path, edit_wish_path(record), new_wish_removal_path(record) ].each do |path|
        get path
        expect(response).to redirect_to(new_session_path), path
      end
      patch wish_path(record), params: { wish: { quantity: "9" } }
      expect(response).to redirect_to(new_session_path)
      delete wish_path(record)
      expect(response).to redirect_to(new_session_path)
      expect(record.reload.quantity).to eq(1)
    end
  end
end

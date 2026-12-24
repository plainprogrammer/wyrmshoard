require "rails_helper"

# Spec 117 Stories 1, 2 and 4 as the collector sends them: the form of a printing wish, the chooser of a wish for any
# printing, Got it itself and its refusals. The write's own rules are `spec/models/wish/got_it_spec.rb`'s.
RSpec.describe "Got it", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }

  def html = Nokogiri::HTML5(response.body)
  def heading = html.at_css("main.c-main.c-page.c-wishes h1")&.text.to_s.squish
  def wanted = html.at_css(".c-pagehead__stats")&.text.to_s.squish
  def got_form = html.at_css("form.c-form")
  def status = html.at_css("#status")&.text.to_s.squish
  def message = html.at_css("#status .c-status__message span")&.text # beside the message's Undo button
  def labels = got_form.css(".c-field__label").map { it.text.squish }
  def value_of(label) = got_form.css(".c-field").find { it.at_css(".c-field__label")&.text == label }&.at_css(".c-field__value")
  def errors = got_form.css(".c-field__error").map(&:text)
  def control(name) = got_form.at_css("[name='#{name}']")
  def finish_options = control("lot[finish]").css("option").map(&:text)
  def chosen(name) = control(name).at_css("option[selected]")&.[]("value").to_s
  def rows = html.css(".c-collection ul.c-list li")
  def printed = rows.map { it.at_css(".is-data").text.squish }
  def choose_links = rows.map { it.at_css("a")["href"] }
  def count_line = html.at_css(".c-section__count")&.text
  def back_links = html.css("form.c-form .c-form__actions a, .c-main > .c-collection > .c-form__actions a, .c-appbar__back").map { it["href"] }.uniq

  def card(name = "Sol Ring") = create(:catalog_identity, name:)

  def set_of(code) = Catalog::Set.find_by(code:) || create(:catalog_set, code:)

  def printing(identity = card, code: "c21", number: "263", finishes: %w[nonfoil foil], **attributes)
    entry = create(:catalog_entry, identity:, set: set_of(code), number:, **attributes)
    create(:mtg_printing, entry:, finishes:).entry
  end

  def wish(entry: nil, identity: nil, of: account, **attributes)
    create(:wish, account: of, identity: entry&.identity || identity, entry:, **attributes)
  end

  def state
    [ Wish.order(:id), Lot.order(:id), Wish::Acquisition.order(:id) ].map { |rows| rows.reload.map(&:attributes) }
  end

  # What a browser would send from the form on the page: every named control's value, a select's first option when none is
  # marked. +lot+ replaces fields.
  def form_fields
    controls = got_form.css("input[name], select[name]").reject { it["type"] == "submit" || it["name"] == "authenticity_token" }
    controls.to_h do |field|
      value = field.name == "select" ? (field.at_css("option[selected]") || field.at_css("option"))&.[]("value") : field["value"]
      [ field["name"], value.to_s ]
    end
  end

  def submit(**lot) = post(got_form["action"], params: form_fields.merge(lot.transform_keys { "lot[#{it}]" }))

  # A Got it sent without a page: what the wish shows now unless +shown+ says otherwise.
  def send_got_it(wish, printing: nil, shown: Wish::GotIt.shown_for(wish), query: {}, **lot)
    post wish_acquisition_path(wish, printing: printing&.external_key, **query),
      params: { lot: { quantity: "1", condition: "", price_paid: "" }.merge(lot), shown: }.compact
  end

  context "when signed in" do
    before { sign_in_as(user) }

    describe "the form of a printing wish" do
      let(:sol) { printing }

      it "opens the form for a printing wish", :aggregate_failures do # AC-1.3
        record = wish(entry: sol, finish: "foil", quantity: 2)

        get new_wish_acquisition_path(record)

        expect(response).to have_http_status(:ok)
        expect(heading).to eq("Got it: Sol Ring")
        expect(html.at_css("title").text).to eq("Got it: Sol Ring · Wyrm's Hoard")
        expect(wanted).to eq("Wanted: C21 · 263 · Foil, want 2.")
        expect(labels).to eq([ "Printing", "Quantity", "Finish", "Condition", "Price paid per copy (USD)" ])
        expect([ value_of("Printing").at_css(".is-data").text, value_of("Finish").text ]).to eq([ "C21 · 263", "Foil" ])
        expect(control("lot[finish]")).to be_nil
        quantity = control("lot[quantity]")
        expect(quantity.attributes.values_at("value", "min", "max").map(&:value)).to eq(%w[2 1 2])
      end

      it "offers Got it, Cancel and a location to add, on a detail page", :aggregate_failures do # AC-1.3
        get new_wish_acquisition_path(wish(entry: sol, finish: "foil"))

        expect(got_form.at_css("p.c-field__hint a[href='#{locations_path}']").text).to eq("Add a location")
        expect(got_form.at_css(".c-form__actions input[type=submit].c-btn--primary")["value"]).to eq("Got it")
        expect(got_form.at_css(".c-form__actions a.c-btn--secondary").text).to eq("Cancel")
        expect(back_links).to eq([ wishes_path ])
        expect(html.at_css("header.c-appbar.c-appbar--detail")).to be_present
        expect(html.css(".c-appbar__nav [aria-current], .c-tabbar [aria-current]")).to be_empty
      end

      it "offers the places and zones after the price, and writes big numbers with a delimiter", :aggregate_failures do
        create(:location, account:, name: "Blue binder")
        create(:deck, account:, name: "Izzet Tempo")
        record = wish(entry: sol, finish: "foil", quantity: 1_200)

        get new_wish_acquisition_path(record)

        expect(wanted).to eq("Wanted: C21 · 263 · Foil, want 1,200.")
        expect(labels.last).to eq("Location")
        expect(control("lot[location_id]").css("optgroup").map { it["label"] }).to eq([ "Places", "Decks" ])
        expect(control("lot[location_id]").at_css("option").text).to eq("No location")
      end

      it "tags a retired printing and still gets it", :aggregate_failures do # AC-1.9
        sol.update!(retired_at: 1.day.ago)
        record = wish(entry: sol, finish: "foil")

        get new_wish_acquisition_path(record)

        expect(value_of("Printing").text.squish).to eq("C21 · 263 · Retired")
        expect(value_of("Printing").at_css(".c-tag").text).to eq("Retired")
        submit
        expect(response).to have_http_status(:see_other)
        expect(account.lots.sole).to have_attributes(entry: sol, quantity: 1)
      end

      it "asks which finish, chooses the only one, and has no field for none", :aggregate_failures do # AC-1.7
        record = wish(entry: sol, quantity: 2)

        get new_wish_acquisition_path(record)

        expect(finish_options).to eq([ "Choose…", "Nonfoil", "Foil" ])
        expect([ chosen("lot[finish]"), control("lot[finish]")["required"] ]).to eq([ "", "required" ])

        get new_wish_acquisition_path(wish(entry: printing(card("Only"), number: "1", finishes: %w[foil])))
        expect(finish_options).to eq([ "Foil" ])

        get new_wish_acquisition_path(wish(entry: printing(card("None"), number: "2", finishes: [])))
        expect([ control("lot[finish]"), labels.include?("Finish") ]).to eq([ nil, false ])
        submit
        expect(account.lots.sole.finish).to be_nil
      end

      it "offers the printing's finishes when the wish's is gone from it" do # AC-1.8
        record = wish(entry: printing(finishes: %w[nonfoil etched]), finish: "foil")

        get new_wish_acquisition_path(record)

        expect(finish_options).to eq([ "Choose…", "Nonfoil", "Etched" ])
      end

      it "ignores printing= for a printing wish", :aggregate_failures do
        record = wish(entry: sol, finish: "foil", quantity: 2)
        other = printing(sol.identity, code: "lea", number: "1")

        [ other.external_key, "nothing", "" ].each do |key|
          get new_wish_acquisition_path(record, printing: key)
          expect(value_of("Printing").text.squish).to eq("C21 · 263"), key.inspect
        end
        send_got_it(record, printing: other)
        expect(account.lots.sole.entry).to eq(sol)
      end
    end

    describe "getting it" do
      let(:sol) { printing }

      it "adds, lowers and says so", :aggregate_failures do # AC-1.1
        blue = create(:location, account:, name: "Blue binder")
        record = wish(entry: sol, finish: "foil", quantity: 3)

        get new_wish_acquisition_path(record)
        submit(quantity: "2", condition: "near_mint", price_paid: "4.50", location_id: blue.id.to_s)

        expect(response).to have_http_status(:see_other).and redirect_to(wishes_path)
        expect(flash[:got_it]).to eq(account.wish_acquisitions.usable.sole.id)
        expect(account.lots.sole).to have_attributes(entry: sol, quantity: 2, finish: "foil", condition: "near_mint",
          price_paid_cents: 450, location: blue)
        expect(record.reload.quantity).to eq(1)
        follow_redirect!
        expect(message).to eq("Added 2 × Sol Ring (C21 · 263) to Blue binder, and you still want 1.")
      end

      it "takes a zone and names its deck" do # AC-4.4
        zone = create(:deck, account:, name: "Izzet Tempo").zone("main")
        record = wish(entry: sol, finish: "foil", quantity: 2)

        send_got_it(record, location_id: zone.id)
        follow_redirect!

        expect(message).to eq("Added 1 × Sol Ring (C21 · 263) to Izzet Tempo › Main, and you still want 1.")
      end

      it "says the wish is done", :aggregate_failures do # AC-1.2
        record = wish(entry: sol, finish: "foil")

        get new_wish_acquisition_path(record)
        submit
        follow_redirect!

        expect(message).to eq("Added 1 × Sol Ring (C21 · 263) to your collection, and the wish is done.")
        expect(account.wishes).to be_empty
      end

      it "writes counts of 1,000 or more with a delimiter" do
        record = wish(entry: sol, finish: "foil", quantity: 2_500)

        send_got_it(record, quantity: "1000")
        follow_redirect!

        expect(message).to eq("Added 1,000 × Sol Ring (C21 · 263) to your collection, and you still want 1,500.")
      end

      it "names the added printing as it is shown, with no language", :aggregate_failures do # decision 3
        japanese = printing(card, language: "ja", localized_name: "太陽の指輪")
        record = wish(entry: japanese, finish: "foil")

        get new_wish_acquisition_path(record)
        expect(heading).to eq("Got it: 太陽の指輪")
        expect(value_of("Printing").text.squish).to eq("C21 · 263 · JA")
        submit
        follow_redirect!

        expect(message).to eq("Added 1 × 太陽の指輪 (C21 · 263) to your collection, and the wish is done.")
      end

      it "escapes a location and a card name in the message", :aggregate_failures do
        box = create(:location, account:, name: "<b>Box</b>")
        record = wish(entry: printing(card("<i>Sol</i>")), finish: "foil")

        send_got_it(record, location_id: box.id)
        follow_redirect!

        expect(response.body).not_to include("<b>Box", "<i>Sol")
        expect(message).to eq("Added 1 × <i>Sol</i> (C21 · 263) to <b>Box</b>, and the wish is done.")
      end

      it "keeps the filter, sort and page", :aggregate_failures do # AC-1.10
        record = wish(entry: sol, finish: "foil", quantity: 2)
        list = wishes_path(q: "sol", sort: "newest", page: 2)

        get new_wish_acquisition_path(record, return_to: list)

        expect(back_links).to eq([ list ])
        expect(got_form["action"]).to eq(wish_acquisition_path(record, printing: sol.external_key, return_to: list))
        submit
        expect(response).to redirect_to(list)
      end

      it "falls back from a return address on another host", :aggregate_failures do
        record = wish(entry: sol, finish: "foil", quantity: 2)
        elsewhere = "https://evil.example/wishlist"

        get new_wish_acquisition_path(record, return_to: elsewhere)
        expect(back_links).to eq([ wishes_path ])
        expect(response.body).not_to include("evil.example")

        send_got_it(record, query: { return_to: elsewhere })
        expect(response).to redirect_to(wishes_path)
      end
    end

    describe "a refused send" do
      let(:sol) { printing }
      let!(:record) { wish(entry: sol, finish: "foil", quantity: 2) }

      it "answers 422 with the sentences and keeps what was typed", :aggregate_failures do # AC-1.5
        blue = create(:location, account:, name: "Blue binder")
        before = state

        [ "3", "0", "", "1.5" ].each do |typed|
          get new_wish_acquisition_path(record)
          submit(quantity: typed, condition: "damaged", price_paid: "4.50", location_id: blue.id.to_s)

          expect(response).to have_http_status(:unprocessable_content), typed.inspect
          expect(errors).to eq([ "Enter a number from 1 to 2." ]), typed.inspect
          expect(control("lot[quantity]")["value"].to_s).to eq(typed)
          expect(control("lot[quantity]")["aria-describedby"]).to eq("lot_quantity-error")
          expect([ chosen("lot[condition]"), control("lot[price_paid]")["value"], chosen("lot[location_id]") ])
            .to eq([ "damaged", "4.50", blue.id.to_s ])
        end
        expect(state).to eq(before)
      end

      it "refuses a send with no quantity field, and never takes the whole wish", :aggregate_failures do # AC-1.5
        before = state

        post wish_acquisition_path(record),
          params: { lot: { condition: "", price_paid: "" }, shown: Wish::GotIt.shown_for(record) }

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "Enter a number from 1 to 2." ])
        expect(control("lot[quantity]")["value"].to_s).to eq("")
        expect(state).to eq(before)
      end

      it "asks for a finish and judges the price as Add a copy does", :aggregate_failures do
        open = wish(entry: printing(card("Any"), number: "1"))
        before = state

        get new_wish_acquisition_path(open)
        submit(price_paid: "1.234")

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "Choose a finish.", "Price paid must be a non-negative amount with at most two decimal places" ])
        expect(control("lot[finish]")["aria-describedby"]).to eq("lot_finish-error")
        expect(state).to eq(before)
      end

      it "says the lot is full", :aggregate_failures do # AC-1.6, AC-4.5
        create(:lot, account:, entry: sol, finish: "foil", quantity: 9_999)
        before = state

        send_got_it(record)

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "One lot can hold at most 9,999 copies." ])
        expect(state).to eq(before)
      end

      it "draws the changed wish again with one sentence", :aggregate_failures do # AC-4.2
        create(:location, account:, name: "Blue binder")
        get new_wish_acquisition_path(record)
        record.update!(quantity: 1)
        before = state

        submit(quantity: "2", condition: "damaged", price_paid: "4.50")

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "This wish changed. Check it and try again." ])
        expect(wanted).to eq("Wanted: C21 · 263 · Foil, want 1.")
        expect([ control("lot[quantity]")["value"], control("lot[quantity]")["max"] ]).to eq(%w[1 1])
        expect([ chosen("lot[condition]"), control("lot[price_paid]")["value"] ]).to eq([ "damaged", "4.50" ])
        expect(state).to eq(before)

        submit # the form drawn again sends the wish as it was read for it
        expect(response).to have_http_status(:see_other)
        expect(account.lots.sole.quantity).to eq(1)
      end

      it "takes a form sent without what it showed as changed", :aggregate_failures do
        before = state

        [ nil, "nothing", { quantity: "2" } ].each do |shown|
          send_got_it(record, shown:)
          expect(response).to have_http_status(:unprocessable_content), shown.inspect
          expect(errors).to eq([ "This wish changed. Check it and try again." ]), shown.inspect
        end
        expect(state).to eq(before)
      end

      it "adds the copies once for one form sent twice", :aggregate_failures do # AC-4.3
        get new_wish_acquisition_path(record)
        action, fields = got_form["action"], form_fields

        post action, params: fields.merge("lot[quantity]" => "1")
        post action, params: fields.merge("lot[quantity]" => "1")

        expect(response).to have_http_status(:unprocessable_content)
        expect([ account.lots.sum(:quantity), record.reload.quantity ]).to eq([ 1, 1 ])

        redrawn = form_fields.merge("lot[quantity]" => "1") # the last of the wish
        post action, params: redrawn
        post action, params: redrawn
        expect(response).to have_http_status(:not_found)
        expect(account.lots.sum(:quantity)).to eq(2)
      end

      it "answers 404 for a location that can't hold the copies", :aggregate_failures do # AC-4.4
        deck = create(:deck, account:)
        theirs = create(:location)
        before = state

        [ theirs.id, deck.location_id, 0, "x" ].each do |bad|
          send_got_it(record, location_id: bad)
          expect(response).to have_http_status(:not_found), bad.inspect
        end
        expect(state).to eq(before)
      end

      it "answers 404, not 500, when the location is removed after it was found", :aggregate_failures do # AC-4.5
        blue = create(:location, account:, name: "Blue binder")
        before = state
        removed = false
        lose_race = lambda do |*, payload|
          next if removed || !payload[:sql].match?(/FROM "locations" WHERE .*"locations"\."id" = /)

          removed = true
          Location.where(id: blue.id).delete_all
        end

        ActiveSupport::Notifications.subscribed(lose_race, "sql.active_record") { send_got_it(record, location_id: blue.id) }

        expect(response).to have_http_status(:not_found)
        expect([ removed, state ]).to eq([ true, before ])
      end

      it "answers 404 for a wish whose collectible the instance no longer registers", :aggregate_failures do
        Catalog::Identity.where(id: record.catalog_identity_id).update_all(collectible_type: "gone")

        get new_wish_acquisition_path(record)
        expect(response).to have_http_status(:not_found)
        send_got_it(record, shown: { quantity: "2", printing: sol.external_key, finish: "foil" })
        expect(response).to have_http_status(:not_found)
      end
    end

    describe "the chooser of a wish for any printing" do
      let(:ring) { card }
      let!(:old) { printing(ring, code: "c21", number: "263", released_on: Date.new(2021, 4, 1)) }
      let!(:japanese) { printing(ring, code: "2x2", number: "7", language: "ja", localized_name: "太陽の指輪", released_on: Date.new(2022, 7, 1)) }

      it "lists the printings a collector may have got", :aggregate_failures do # AC-2.1
        printing(ring, code: "lea", number: "1", retired_at: 1.day.ago)
        printing(ring, code: "tc21", number: "2", kind: "token")
        printing(ring, code: "cmd", number: "3", finishes: %w[nonfoil])
        printing(card("Shock"), code: "m10", number: "4")
        record = wish(identity: ring, finish: "foil", quantity: 2)

        get new_wish_acquisition_path(record)

        expect(response).to have_http_status(:ok)
        expect(heading).to eq("Which printing did you get?")
        expect(wanted).to eq("Wanted: Any printing · Foil, want 2.")
        expect(html.at_css("meta[name=turbo-cache-control]")["content"]).to eq("no-cache")
        expect(html.at_css("section.c-group h2.c-section__title").text).to eq("Sol Ring")
        expect(count_line).to eq("2 in Foil")
        expect(printed).to eq([ "2X2 · 7 · JA", "C21 · 263" ])
      end

      it "names each row's Choose, and draws the Set select and Cancel with no pager", :aggregate_failures do # AC-2.1
        record = wish(identity: ring, finish: "foil", quantity: 2)

        get new_wish_acquisition_path(record)

        expect(rows.map { it.at_css("a.c-btn--secondary.c-btn--sm").text.squish }).to eq([ "Choose Sol Ring 2X2 · 7 · JA", "Choose Sol Ring C21 · 263" ])
        expect(rows.first.at_css("a .c-sr").text).to eq(" Sol Ring 2X2 · 7 · JA")
        expect(html.css("select[name=set] option").map(&:text)).to eq([ "All sets", "Set 2X2 (2X2)", "Set C21 (C21)" ])
        expect(html.at_css("form.c-filterbar[method=get]")["action"]).to eq(new_wish_acquisition_path(record))
        expect(html.at_css(".c-filterbar input[type=submit]")["value"]).to eq("Filter")
        expect(html.at_css(".c-pager, form.c-form")).to be_nil
        expect(back_links).to eq([ wishes_path ])
      end

      it "opens a chosen printing and gets it", :aggregate_failures do # AC-2.3
        get new_wish_acquisition_path(wish(identity: ring, finish: "foil", quantity: 2))

        get choose_links.first
        expect(heading).to eq("Got it: Sol Ring")
        expect(wanted).to eq("Wanted: Any printing · Foil, want 2.")
        expect(value_of("Printing").text.squish).to eq("2X2 · 7 · JA")
        submit
        follow_redirect!
        expect(message).to eq("Added 2 × 太陽の指輪 (2X2 · 7) to your collection, and the wish is done.")
        expect(account.lots.sole).to have_attributes(entry: japanese, quantity: 2, finish: "foil")
      end

      it "counts every printing for a wish for any finish", :aggregate_failures do
        get new_wish_acquisition_path(wish(identity: ring))
        expect(count_line).to eq("2 printings")

        lone = card("Lone")
        printing(lone, code: "m10", number: "1")
        get new_wish_acquisition_path(wish(identity: lone))
        expect(count_line).to eq("1 printing")
      end

      def many_in_one_set = 13.times { printing(ring, code: "sld", number: (it + 1).to_s) }

      def query_of(address) = Rack::Utils.parse_query(URI.parse(address).query).values_at("set", "page", "return_to")

      it "pages the chooser and narrows it to a set", :aggregate_failures do # AC-2.2
        many_in_one_set
        record = wish(identity: ring, finish: "foil", quantity: 2)
        list = wishes_path(q: "sol", sort: "newest", page: 2)

        get new_wish_acquisition_path(record, return_to: list)
        expect([ rows.size, count_line, html.at_css(".c-pager__position").text ]).to eq([ 12, "15 in Foil", "Page 1 of 2" ])
        expect(html.at_css(".c-filterbar input[name=return_to]")["value"]).to eq(list)

        get new_wish_acquisition_path(record, set: "sld", return_to: list)
        expect(count_line).to eq("13 in Foil")
        expect(html.at_css("select[name=set] option[selected]")["value"]).to eq("sld")
        expect(html.at_css(".c-pager a[rel=next]")["href"]).to eq(new_wish_acquisition_path(record, page: 2, return_to: list, set: "sld"))
      end

      it "keeps the set, the page and the list's address to the form and back", :aggregate_failures do # AC-2.2
        many_in_one_set
        list = wishes_path(q: "sol", sort: "newest", page: 2)

        get new_wish_acquisition_path(wish(identity: ring, finish: "foil"), set: "sld", page: "2", return_to: list)
        expect([ rows.size, html.at_css(".c-pager__position").text ]).to eq([ 1, "Page 2 of 2" ])
        expect(query_of(choose_links.sole)).to eq([ "sld", "2", list ])
        expect(back_links).to eq([ list ])

        get choose_links.sole
        expect(query_of(got_form["action"])).to eq([ "sld", "2", list ])
        expect(back_links).to eq([ list ])
      end

      it "goes back to the chooser with no alert when no printing is sent", :aggregate_failures do
        record = wish(identity: ring, quantity: 2)
        before = state

        send_got_it(record, query: { set: "c21", page: "2", return_to: wishes_path(sort: "newest") })

        expect(response).to have_http_status(:see_other)
          .and redirect_to(new_wish_acquisition_path(record, set: "c21", page: "2", return_to: wishes_path(sort: "newest")))
        expect(flash[:alert]).to be_nil
        expect(state).to eq(before)
      end

      it "goes back to the chooser with the alert when the changed wish can't list the printing", :aggregate_failures do # AC-4.2
        plain = printing(ring, code: "cmd", number: "3", finishes: %w[nonfoil])
        record = wish(identity: ring, quantity: 2)
        list = wishes_path(sort: "newest")
        get new_wish_acquisition_path(record, printing: plain.external_key, set: "cmd", page: "1", return_to: list)
        record.update!(finish: "foil")
        before = state

        submit

        expect(response).to have_http_status(:see_other)
          .and redirect_to(new_wish_acquisition_path(record, set: "cmd", page: "1", return_to: list))
        expect(state).to eq(before)
        follow_redirect!
        expect(status).to eq("This wish changed. Check it and try again.")
        expect(html.at_css("#status .c-status__message--alert")).to be_present
      end

      it "draws the form again when the changed wish can still list the printing", :aggregate_failures do
        record = wish(identity: ring, quantity: 2)
        get new_wish_acquisition_path(record, printing: old.external_key)
        record.update!(finish: "nonfoil")

        submit

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors).to eq([ "This wish changed. Check it and try again." ])
        expect(value_of("Finish").text).to eq("Nonfoil")
        expect(account.lots).to be_empty
      end

      it "says so when there is no printing", :aggregate_failures do # AC-2.5
        bare = card("Bare")
        printing(bare, code: "cmd", number: "1", finishes: %w[nonfoil])

        {
          wish(identity: card("Nothing")) => "No printing of this card can be added.",
          wish(identity: bare, finish: "foil") => "No printing of this card can be added in Foil. Edit the wish to change its finish."
        }.each do |record, sentence|
          get new_wish_acquisition_path(record)

          expect(response).to have_http_status(:ok)
          expect(heading).to eq("Which printing did you get?")
          expect(html.at_css("p.c-empty").text).to eq(sentence)
          expect(html.at_css("main select, main .c-pager, main ul, main section, main form")).to be_nil
          expect(html.css("main a").map { [ it.text, it["href"] ] }).to eq([ [ "Cancel", wishes_path ] ])
        end
      end

      it "answers 404 for a printing that is not a choice", :aggregate_failures do # AC-2.4
        record = wish(identity: ring, finish: "foil")
        refused = [ printing(card("Shock"), code: "m10", number: "4"), printing(ring, code: "lea", number: "1", retired_at: 1.day.ago),
          printing(ring, code: "cmd", number: "3", finishes: %w[nonfoil]) ].map(&:external_key) + [ "nothing" ]
        before = state

        refused.each do |key|
          get new_wish_acquisition_path(record, printing: key)
          expect(response).to have_http_status(:not_found), key.inspect
          post wish_acquisition_path(record, printing: key),
            params: { lot: { quantity: "1" }, shown: Wish::GotIt.shown_for(record) }
          expect(response).to have_http_status(:not_found), key.inspect
        end
        expect(state).to eq(before)
      end

      it "runs the same number of queries for 1 and 30 choices", :aggregate_failures do
        lone = card("Lone")
        first = printing(lone, code: "m10", number: "1")
        record = wish(identity: lone, finish: "foil")
        pages = [ new_wish_acquisition_path(record), new_wish_acquisition_path(record, printing: first.external_key) ]
        pages.each { get it } # warm: the first request loads schema
        few = pages.map { |page| count_queries { get page } }

        29.times { printing(lone, code: "m10", number: (it + 2).to_s) }

        expect(pages.map { |page| count_queries { get page } }).to eq(few)
        get pages.first
        expect([ rows.size, count_line ]).to eq([ 12, "30 in Foil" ])
      end
    end

    it "answers 404 for another account's wish", :aggregate_failures do # AC-4.1
      sol = printing
      theirs = wish(entry: sol, of: create(:user).account)
      any = wish(identity: sol.identity, of: create(:user).account)
      before = state

      [ theirs, any ].each do |record|
        get new_wish_acquisition_path(record)
        expect(response).to have_http_status(:not_found)
        get new_wish_acquisition_path(record, printing: sol.external_key)
        expect(response).to have_http_status(:not_found)
        send_got_it(record, printing: sol)
        expect(response).to have_http_status(:not_found)
      end
      expect(state).to eq(before)
    end

    it "holds Got it, Edit, Remove in the row's menu", :aggregate_failures do # AC-1.10
      sol = printing
      record = wish(entry: sol)
      list = wishes_path(sort: "newest")

      get list

      menu = html.at_css("ul.c-wishlist li.c-wish .c-menu__list")
      expect(menu.element_children.map { it["class"] }).to eq([ "c-menu__item", "c-menu__item", "c-menu__sep", "c-menu__item c-menu__item--danger" ])
      expect(menu.css("a").map(&:text)).to eq([ "Got it", "Edit", "Remove" ])
      expect(menu.at_css("a")["href"]).to eq(new_wish_acquisition_path(record, return_to: list))
    end
  end

  describe "what a hand-made address or a lost race can't do" do
    before { sign_in_as(user) }

    it "answers a nested set or page as if none was named", :aggregate_failures do
      settled = wish(entry: printing(card("Settled")))
      any = wish(identity: printing(card("Any"), number: "1").identity)

      [ settled, any ].each do |record|
        get new_wish_acquisition_path(record), params: { set: { a: "b" }, page: { a: "b" } }

        expect(response).to have_http_status(:ok), record.card_name
      end
    end

    it "shows why a finish was refused when the printing lists none", :aggregate_failures do
      record = wish(entry: printing(finishes: []))
      before = state

      post wish_acquisition_path(record),
        params: { lot: { quantity: "1", finish: "foil" }, shown: Wish::GotIt.shown_for(record) }

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors).to eq([ "Finish isn't available for this printing" ])
      expect(got_form.at_css("select[name='lot[finish]']")).to be_nil
      expect(state).to eq(before)
    end

    it "sends back the wish it judged, not one edited after the add was refused", :aggregate_failures do # decision 6
      entry = printing
      other = printing(entry.identity, number: "264")
      record = wish(entry:, finish: "foil")
      create(:lot, account:, entry:, finish: "foil", quantity: 9_999)
      shown = Wish::GotIt.shown_for(record)
      # Another request names the other printing as soon as the refused write rolls back.
      edit = lambda do |*, payload|
        Wish.where(id: record.id).update_all(catalog_entry_id: other.id) if payload[:sql].start_with?("ROLLBACK")
      end

      ActiveSupport::Notifications.subscribed(edit, "sql.active_record") do
        post wish_acquisition_path(record), params: { lot: { quantity: "1" }, shown: }
      end

      expect(record.reload.catalog_entry_id).to eq(other.id)
      expect(response).to have_http_status(:unprocessable_content)
      expect(control("shown[printing]")["value"]).to eq(entry.external_key)
    end
  end

  describe "signed out" do
    it "goes to sign in", :aggregate_failures, :public_catalog do # AC-4.1
      record = create(:wish, identity: create(:catalog_identity))
      before = state

      get new_wish_acquisition_path(record)
      expect(response).to redirect_to(new_session_path)
      send_got_it(record)
      expect(response).to redirect_to(new_session_path)
      expect(state).to eq(before)
    end
  end
end

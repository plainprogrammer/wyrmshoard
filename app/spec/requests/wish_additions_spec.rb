require "rails_helper"

# Spec 110 Stories 2 and 5: "Add to wishlist" from a card page (its menu item, the form, the write) and the card page's
# "On your wishlist" line.
RSpec.describe "Adding to the wishlist from a card", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:bolt) { create(:catalog_identity, name: "Lightning Bolt") }
  let(:entry) { printing(bolt) }

  def html = Nokogiri::HTML5(response.body)
  def field(name) = html.at_css("[name='wish[#{name}]']")
  def notice = html.at_css("#status")&.text.to_s.squish
  def line = html.at_css("p.c-wish__onlist")
  def menu_items = html.css(".c-item__actions .c-menu__list > *")
  def add_link = html.at_css("a.c-menu__item[href*='/wishes/new']")

  def printing(identity, code: "m10", number: "146", finishes: %w[nonfoil foil], faces: nil, **attributes)
    set = Catalog::Set.find_by(code:) || create(:catalog_set, code:)
    entry = create(:catalog_entry, identity:, set:, number:, name: identity.name, **attributes)
    create(:mtg_printing, **{ entry:, finishes:, faces: }.compact).entry
  end

  def add(to = entry, query: {}, **fields)
    post catalog_entry_wish_additions_path(to, **query), params: { wish: { printing: "any", finish: "", quantity: "1" }.merge(fields) }
  end

  def error_of(name)
    message = html.at_css("#wish_#{name}-error")
    expect(field(name)["aria-describedby"].to_s.split).to include(message["id"])
    expect(field(name).ancestors(".c-field--invalid")).not_to be_empty
    message.text
  end

  context "when signed in" do
    before { sign_in_as(user) }

    describe "the card page's menu" do
      it "offers Add to wishlist first, with the bookmark, before the source link", :aggregate_failures do
        get catalog_entry_path(entry)

        expect(menu_items.map { it.text.squish }).to eq([ "Add to wishlist", "View on Scryfall" ])
        expect(add_link["href"]).to eq(new_catalog_entry_wish_addition_path(entry))
        expect(add_link.at_css("svg[aria-hidden=true] path")["d"]).to eq("M6 3h12v18l-6-4-6 4z")
      end

      it "is drawn for the item alone, with no source link", :aggregate_failures do
        unlinked = printing(bolt, number: "147")
        MTG::Printing.find_by!(catalog_entry_id: unlinked.id).update!(scryfall_uri: "https://example.com/x")

        get catalog_entry_path(unlinked)

        expect(menu_items.map { it.text.squish }).to eq([ "Add to wishlist" ])
      end

      it "answers 404 and offers no item for a retired or non-card printing", :aggregate_failures do # AC-2.8
        [ printing(bolt, number: "1", retired_at: 1.day.ago), printing(bolt, number: "2", kind: "token") ].each do |bad|
          get catalog_entry_path(bad)
          expect(response).to have_http_status(:ok), bad.number
          expect(add_link).to be_nil, bad.number

          get new_catalog_entry_wish_addition_path(bad)
          expect(response).to have_http_status(:not_found), bad.number
          add(bad)
          expect(response).to have_http_status(:not_found), bad.number
        end
        expect(Wish.count).to eq(0)
      end

      it "answers 404 for an unknown key", :aggregate_failures do
        get "/catalog/entries/nothing/wishes/new"
        expect(response).to have_http_status(:not_found)
        post "/catalog/entries/nothing/wishes", params: { wish: { quantity: "1" } }
        expect(response).to have_http_status(:not_found)
      end
    end

    describe "the form" do
      it "shows the fields in order with the defaults", :aggregate_failures do # AC-2.1
        get new_catalog_entry_wish_addition_path(entry)

        expect(response).to have_http_status(:ok)
        expect(html.css("form.c-form [name^='wish[']").map { it["name"] }.uniq)
          .to eq(%w[wish[printing] wish[finish] wish[quantity] wish[price] wish[note]])
        expect(html.css("fieldset.c-choices label.c-check").map { it.text.squish }).to eq([ "Any printing", "This printing, M10 · 146" ])
        expect(html.at_css("input[name='wish[printing]'][checked]")["value"]).to eq("any")
        expect(html.css("select[name='wish[finish]'] option").map(&:text)).to eq([ "Any finish", "Nonfoil", "Foil" ])
        expect(html.at_css("select[name='wish[finish]'] option[selected]")).to be_nil
        expect([ field("quantity")["value"], field("price")["value"].to_s, field("note")["value"].to_s ]).to eq([ "1", "", "" ])
      end

      it "names the card, prices in the account's currency and goes back to the card", :aggregate_failures do # AC-2.1
        account.update!(currency: "EUR")

        get new_catalog_entry_wish_addition_path(entry)

        expect(html.at_css("main.c-main.c-page.c-wishes h1").text).to eq("Add Lightning Bolt to your wishlist")
        expect(html.at_css("form.c-form")["action"]).to eq(catalog_entry_wish_additions_path(entry))
        expect(html.at_css("label[for=wish_price]").text).to eq("Price you'd pay (EUR)")
        expect(field("price").previous_element.text).to eq("€")
        expect(html.at_css("input[type=submit]")["value"]).to eq("Add to wishlist")
        expect(html.css("form.c-form .c-form__actions a, .c-appbar__back").map { it["href"] }.uniq).to eq([ catalog_entry_path(entry) ])
        expect(html.css(".c-appbar__nav [aria-current], .c-tabbar [aria-current]")).to be_empty
      end

      it "reads a card with many printings in a fixed number of queries", :aggregate_failures do
        get new_catalog_entry_wish_addition_path(entry) # warm-up
        few = count_queries { get new_catalog_entry_wish_addition_path(entry) }

        12.times { printing(bolt, number: (200 + it).to_s, finishes: %w[nonfoil etched]) }

        expect(count_queries { get new_catalog_entry_wish_addition_path(entry) }).to eq(few)
        expect(html.css("select[name='wish[finish]'] option").map(&:text)).to eq([ "Any finish", "Nonfoil", "Foil", "Etched" ])
      end
    end

    describe "adding" do
      it "adds an any-printing wish and returns to the card", :aggregate_failures do # AC-1.1
        create(:lot, account:, entry:)

        add(quantity: "2")

        expect(response).to have_http_status(:see_other).and redirect_to(catalog_entry_path(entry))
        follow_redirect!
        expect(notice).to eq("Added Lightning Bolt to your wishlist.")
        expect(account.wishes.map { [ it.identity, it.entry, it.finish, it.quantity ] }).to eq([ [ bolt, nil, nil, 2 ] ])
        get wishes_path
        expect(html.css("ul.c-wishlist .c-wish__body > *").map { it.text.squish })
          .to eq([ "Lightning Bolt", "Any printing · Any finish", "Want 2 · You own 1" ])
      end

      it "adds the same printing and finish again", :aggregate_failures do # AC-1.2
        add(printing: "this", finish: "foil", quantity: "2")
        add(printing: "this", finish: "foil", quantity: "1")

        follow_redirect!
        expect(notice).to eq("You now want 3.")
        expect(account.wishes.map { [ it.entry, it.finish, it.quantity ] }).to eq([ [ entry, "foil", 3 ] ])
      end

      it "adds a printing wish with price and note", :aggregate_failures do # AC-2.2
        add(printing: "this", finish: "foil", price: "4.00", note: "for the cube")

        get wishes_path
        row = html.at_css("ul.c-wishlist li.c-wish")
        expect(row.css(".c-wish__body > *, .c-wish__prices > *").map { it.text.squish })
          .to eq([ "Lightning Bolt", "M10 · 146 · Foil", "Want 1 · You own 0", "Note: for the cube", "No market price", "You'd pay $4.00" ])
      end

      it "keeps a price and note left blank and replaces them when given", :aggregate_failures do # AC-2.5
        add(price: "4", note: "first")

        add(price: "", note: "")
        expect(account.wishes.sole.attributes.values_at("max_price_cents", "note", "quantity")).to eq([ 400, "first", 2 ])

        add(price: "2.50", note: "second")
        expect(account.wishes.sole.attributes.values_at("max_price_cents", "note", "quantity")).to eq([ 250, "second", 3 ])
      end

      it "takes the card and the printing from the address only", :aggregate_failures do
        other = printing(create(:catalog_identity, name: "Shock"), code: "lea", number: "1")
        theirs = create(:user).account

        post catalog_entry_wish_additions_path(entry), params: { entry_external_key: entry.external_key, account_id: theirs.id,
          wish: { printing: other.external_key, quantity: "1", catalog_entry_id: other.id, catalog_identity_id: other.catalog_identity_id, account_id: theirs.id } }

        expect(Wish.sole.attributes.values_at("account_id", "catalog_identity_id", "catalog_entry_id")).to eq([ account.id, bolt.id, nil ])
      end

      {
        "a finish the printing doesn't come in (AC-1.3)" => [ { printing: "this", finish: "etched" }, "finish", "That printing doesn't come in Etched." ],
        "a finish no printing of the card comes in (AC-2.9)" => [ { finish: "etched" }, "finish", "No printing of this card comes in Etched." ],
        "a finish nobody knows" => [ { finish: "shiny" }, "finish", "Choose one of the listed finishes." ],
        "a quantity of none (AC-2.3)" => [ { quantity: "0" }, "quantity", "Enter a number from 1 to 9,999." ],
        "a quantity that isn't a whole number (AC-2.3)" => [ { quantity: "1.5" }, "quantity", "Enter a number from 1 to 9,999." ],
        "a price with three decimals (AC-2.3)" => [ { price: "1.234" }, "price", "Price must be a non-negative amount with at most two decimal places." ],
        "a price over the most (AC-2.3)" => [ { price: "100000000" }, "price", "Price can be at most 99,999,999.99." ],
        "a long note (AC-2.3)" => [ { note: "n" * 201 }, "note", "Note must be at most 200 characters." ]
      }.each do |description, (fields, name, message)|
        it "answers 422, keeps what was typed and writes nothing for #{description}", :aggregate_failures do
          add(**{ note: "typed" }.merge(fields))

          expect(response).to have_http_status(:unprocessable_content)
          expect(Wish.count).to eq(0)
          expect(error_of(name)).to eq(message)
          expect(field("note")["value"]).to eq(fields.fetch(:note, "typed"))
          expect(html.at_css("input[name='wish[printing]'][checked]")["value"]).to eq(fields.fetch(:printing, "any"))
        end
      end

      it "answers 422 for a sum over 9,999 and leaves the wish (AC-2.4)", :aggregate_failures do
        wish = create(:wish, account:, identity: bolt, quantity: 9_000)

        add(quantity: "1000")

        expect(response).to have_http_status(:unprocessable_content)
        expect(error_of("quantity")).to eq("A wish can hold at most 9,999. You already want 9,000.")
        expect(field("quantity")["value"]).to eq("1000")
        expect(wish.reload.quantity).to eq(9_000)
      end
    end

    describe "the card page's line (AC-5.1)" do
      it "reads \"want 3\" for two wishes, none without", :aggregate_failures do
        other = printing(bolt, code: "lea", number: "161")
        create(:wish, identity: bolt, quantity: 5) # another account's
        get catalog_entry_path(entry)
        expect(line).to be_nil

        create(:wish, account:, identity: bolt, quantity: 1)
        create(:wish, account:, entry: other, quantity: 2)
        get catalog_entry_path(entry)

        expect(line.text.squish).to eq("On your wishlist: want 3")
        expect(line.at_css("a").text).to eq("your wishlist")
        expect(line.at_css("a")["href"]).to eq(wishes_path)
        face = html.at_css("section.c-face")
        expect(face.element_children.map { it["class"].to_s.split.first }).to eq(%w[c-item__type c-wish__onlist c-rules])
        expect(html.css("p.c-wish__onlist").size).to eq(1)
      end

      it "shows it once, on the first face of a card with two", :aggregate_failures do
        faces = %w[Stomp Giant].map { { "name" => it, "type_line" => "Instant", "oracle_text" => "#{it} text." } }
        two = printing(bolt, number: "2", faces:)
        create(:wish, account:, identity: bolt)

        get catalog_entry_path(two)

        expect(html.css("p.c-wish__onlist").size).to eq(1)
        expect(html.at_css("section.c-face p.c-wish__onlist")).to be_present
        expect(html.css("section.c-face").last.at_css("p.c-wish__onlist")).to be_nil
      end

      it "shows the line for a printing whose record has no faces", :aggregate_failures do
        faceless = printing(bolt, number: "3", faces: [])
        bare = create(:catalog_entry, identity: bolt, set: faceless.set, number: "4")
        create(:wish, account:, identity: bolt, quantity: 2)

        [ faceless, bare ].each do |page|
          get catalog_entry_path(page)
          expect(html.css("p.c-wish__onlist").map { it.text.squish }).to eq([ "On your wishlist: want 2" ]), page.number
          expect(html.at_css(".c-item__head ~ p.c-wish__onlist")).to be_present, page.number
        end
      end

      it "is on the quick add's refused re-render", :aggregate_failures do
        create(:lot, account:, entry:, quantity: Lot::MAX_QUANTITY)
        create(:wish, account:, identity: bolt, quantity: 3)

        post catalog_entry_quick_add_path(entry)

        expect(response).to have_http_status(:unprocessable_content)
        expect(line.text.squish).to eq("On your wishlist: want 3")
      end
    end

    it "keeps the collection context through the form and back", :aggregate_failures do
      get catalog_entry_path(entry, from: "collection")
      expect(add_link["href"]).to eq(new_catalog_entry_wish_addition_path(entry, from: "collection"))

      get add_link["href"]
      expect(html.at_css("form.c-form")["action"]).to eq(catalog_entry_wish_additions_path(entry, from: "collection"))
      expect(html.css("form.c-form .c-form__actions a, .c-appbar__back").map { it["href"] }.uniq)
        .to eq([ catalog_entry_path(entry, from: "collection") ])

      add(query: { from: "collection" }, quantity: "0")
      expect(html.at_css("form.c-form")["action"]).to eq(catalog_entry_wish_additions_path(entry, from: "collection"))

      add(query: { from: "collection" })
      expect(response).to redirect_to(catalog_entry_path(entry, from: "collection"))
    end
  end

  context "when a visitor is on an open catalog", :public_catalog do
    before { create(:user) } # with no account yet every visit goes to the first-run page

    it "offers nothing to a visitor and sends the form's address to sign in", :aggregate_failures do # AC-2.7
      create(:wish, identity: bolt)

      get catalog_entry_path(entry)
      expect(response).to have_http_status(:ok)
      expect(add_link).to be_nil
      expect(line).to be_nil

      get new_catalog_entry_wish_addition_path(entry)
      expect(response).to redirect_to(new_session_path)
      expect { add }.not_to change(Wish, :count)
      expect(response).to redirect_to(new_session_path)
    end
  end
end

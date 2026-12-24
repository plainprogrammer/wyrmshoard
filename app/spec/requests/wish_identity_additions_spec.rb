require "rails_helper"

# Spec 110 AC-2.6 and AC-2.7 (decision 3): "Add to wishlist" from a card's printings page. The card comes from the address,
# the wish is for any printing, and the collector goes back to the printings page they came from.
RSpec.describe "Adding to the wishlist from a card's printings page", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:bolt) { create(:catalog_identity, name: "Lightning Bolt") }

  def html = Nokogiri::HTML5(response.body)
  def field(name) = html.at_css("[name='wish[#{name}]']")
  def notice = html.at_css("#status")&.text.to_s.squish
  def add_link = html.at_css(".c-pagehead__actions a.c-menu__item")

  def printing(identity, code: "m10", number: "146", finishes: %w[nonfoil foil], **attributes)
    set = Catalog::Set.find_by(code:) || create(:catalog_set, code:)
    entry = create(:catalog_entry, identity:, set:, number:, name: identity.name, **attributes)
    create(:mtg_printing, entry:, finishes:).entry
  end

  def add(to = bolt, query: {}, **fields)
    post catalog_identity_wish_additions_path(to, **query), params: { wish: { finish: "", quantity: "1" }.merge(fields) }
  end

  # The printings page as a collector reached it, filtered to a set.
  def came_from = catalog_identity_path(bolt, set: "m10", page: 1)

  context "when signed in" do
    before do
      sign_in_as(user)
      printing(bolt)
    end

    describe "the printings page's menu" do
      it "offers Add to wishlist under More actions in the page head, carrying the page's address", :aggregate_failures do
        get came_from

        expect(html.at_css(".c-pagehead__actions details.c-menu summary")["aria-label"]).to eq("More actions")
        expect(html.css(".c-pagehead__actions .c-menu__list > *").map { it.text.squish }).to eq([ "Add to wishlist" ])
        expect(add_link["href"]).to eq(new_catalog_identity_wish_addition_path(bolt, return_to: came_from))
        expect(add_link.at_css("svg[aria-hidden=true] path")["d"]).to eq("M6 3h12v18l-6-4-6 4z")
        expect(html.at_css("main.c-main.c-wishes")).to be_present
      end

      it "leaves the tiles as they were" do
        get came_from

        expect(html.css(".c-grid a[href*='/wishes/new']")).to be_empty
      end
    end

    describe "the form" do
      it "shows Any printing with its hint and no printing choice", :aggregate_failures do # decision 3
        get new_catalog_identity_wish_addition_path(bolt, return_to: came_from)

        expect(response).to have_http_status(:ok)
        expect(html.at_css("main.c-main.c-page.c-wishes h1").text).to eq("Add Lightning Bolt to your wishlist")
        expect(html.css("[name='wish[printing]'], fieldset.c-choices")).to be_empty
        expect(html.css("form.c-form .c-field:first-of-type p").map { it.text.squish })
          .to eq([ "Printing", "Any printing", "To ask for one printing, open it and choose Add to wishlist there." ])
        expect(html.css("select[name='wish[finish]'] option").map(&:text)).to eq([ "Any finish", "Nonfoil", "Foil" ])
        expect(field("quantity")["value"]).to eq("1")
      end

      it "sends its form and its Cancel back to the page it came from", :aggregate_failures do
        get new_catalog_identity_wish_addition_path(bolt, return_to: came_from)

        expect(html.at_css("form.c-form")["action"]).to eq(catalog_identity_wish_additions_path(bolt, return_to: came_from))
        expect(html.css("form.c-form .c-form__actions a, .c-appbar__back").map { it["href"] }.uniq).to eq([ came_from ])
        expect(html.css(".c-appbar__nav [aria-current], .c-tabbar [aria-current]")).to be_empty
      end

      it "goes back to the card's printings page for an address off this instance", :aggregate_failures do
        get new_catalog_identity_wish_addition_path(bolt, return_to: "https://evil.example/x")

        expect(html.at_css("form.c-form")["action"]).to eq(catalog_identity_wish_additions_path(bolt))
        expect(html.css("form.c-form .c-form__actions a, .c-appbar__back").map { it["href"] }.uniq).to eq([ catalog_identity_path(bolt) ])
      end
    end

    describe "adding" do
      it "adds from the printings page and returns to the same filtered page", :aggregate_failures do # AC-2.6
        add(query: { return_to: came_from }, quantity: "2")

        expect(response).to have_http_status(:see_other).and redirect_to(came_from)
        follow_redirect!
        expect(notice).to eq("Added Lightning Bolt to your wishlist.")
        expect(account.wishes.map { [ it.identity, it.entry, it.finish, it.quantity ] }).to eq([ [ bolt, nil, nil, 2 ] ])

        add(query: { return_to: came_from })
        follow_redirect!
        expect(notice).to eq("You now want 3.")
      end

      it "goes to the printings page for a missing or off-site return address", :aggregate_failures do
        [ nil, "https://evil.example/x", "//evil.example/x" ].each do |address|
          add(query: { return_to: address }.compact)

          expect(response).to redirect_to(catalog_identity_path(bolt)), address.inspect
        end
      end

      it "ignores wish[printing] on the printings route" do
        add(printing: "this")

        expect(account.wishes.sole.attributes.values_at("catalog_identity_id", "catalog_entry_id")).to eq([ bolt.id, nil ])
      end

      it "takes the card from the address only", :aggregate_failures do
        other = printing(create(:catalog_identity, name: "Shock"), code: "lea", number: "1")

        post catalog_identity_wish_additions_path(bolt, entry_external_key: other.external_key),
          params: { identity_external_key: other.identity.external_key, wish: { printing: "this", quantity: "1" } }

        expect(Wish.sole.attributes.values_at("account_id", "catalog_identity_id", "catalog_entry_id")).to eq([ account.id, bolt.id, nil ])
      end

      it "answers 422, keeping the form, for a finish no printing of the card comes in", :aggregate_failures do
        add(query: { return_to: came_from }, finish: "etched", note: "typed")

        expect(response).to have_http_status(:unprocessable_content)
        expect(Wish.count).to eq(0)
        expect(html.at_css("#wish_finish-error").text).to eq("No printing of this card comes in Etched.")
        expect(field("note")["value"]).to eq("typed")
        expect(html.at_css("form.c-form")["action"]).to eq(catalog_identity_wish_additions_path(bolt, return_to: came_from))
        expect(html.at_css(".c-field__hint").text).to eq("To ask for one printing, open it and choose Add to wishlist there.")
      end

      it "answers 422 for a sum over 9,999 and leaves the wish", :aggregate_failures do
        wish = create(:wish, account:, identity: bolt, quantity: 9_000)

        add(quantity: "1000")

        expect(response).to have_http_status(:unprocessable_content)
        expect(html.at_css("#wish_quantity-error").text).to eq("A wish can hold at most 9,999. You already want 9,000.")
        expect(wish.reload.quantity).to eq(9_000)
      end
    end

    it "answers 404 for a card with no printing to wish for and for an unknown key", :aggregate_failures do
      retired = create(:catalog_identity)
      printing(retired, number: "1", retired_at: 1.day.ago)
      token = create(:catalog_identity)
      printing(token, number: "2", kind: "token")

      [ retired, token, create(:catalog_identity) ].each do |identity|
        get new_catalog_identity_wish_addition_path(identity)
        expect(response).to have_http_status(:not_found)
        add(identity)
        expect(response).to have_http_status(:not_found)
      end
      get "/catalog/identities/nothing/wishes/new"
      expect(response).to have_http_status(:not_found)
      post "/catalog/identities/nothing/wishes", params: { wish: { quantity: "1" } }
      expect(response).to have_http_status(:not_found)
      expect(Wish.count).to eq(0)
    end
  end

  context "when a visitor is on an open catalog", :public_catalog do
    before do
      create(:user) # with no account yet every visit goes to the first-run page
      printing(bolt)
    end

    it "offers nothing to a visitor and sends the form's address to sign in", :aggregate_failures do # AC-2.7
      get catalog_identity_path(bolt)
      expect(response).to have_http_status(:ok)
      expect(html.css(".c-pagehead__actions, a[href*='/wishes']")).to be_empty

      get new_catalog_identity_wish_addition_path(bolt)
      expect(response).to redirect_to(new_session_path)
      expect { add }.not_to change(Wish, :count)
      expect(response).to redirect_to(new_session_path)
    end
  end
end

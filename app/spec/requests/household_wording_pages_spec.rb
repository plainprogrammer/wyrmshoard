require "rails_helper"

# Spec 127 Story 1: the pages of the household collection name it, in the words of spec 123 decision 14, and the own
# collection's and a visitor's read as before (AC-3.1, AC-3.2). The sweep (`household_wording_spec.rb`) covers what a
# filled collection draws; these examples cover the empty states and the exact words.
RSpec.describe "The household collection's words on its pages", type: :request do
  include CollectionPagesHelpers

  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:card) { import_printing(name: "House Card", set: create(:catalog_set, code: "c21"), number: "263") }

  def html = Nokogiri::HTML5(response.body)
  def text(selector) = html.css(selector).map { it.text.squish }
  def title = html.at_css("title").text
  def empty_sentences = text("main .c-empty")
  def search_field = html.at_css("main input[name=q]").to_h.values_at("placeholder", "aria-label")

  def work_in_the_household_collection
    sign_in_as(member)
    use_household_collection(member)
  end

  # The five filters that match nothing, each with its sentence, over a placed lot and an empty place.
  def no_match_sentences
    create(:lot, account: shared, entry: card, location: create(:location, account: shared, name: "Shelf"))
    box = create(:location, account: shared, name: "Box")
    {
      { q: "zzz" } => %(No cards in the household collection match "zzz".),
      { location: "none" } => "No cards in the household collection are without a location.",
      { location: "none", q: "zzz" } => %(No cards in the household collection match "zzz" without a location.),
      { location: box.id } => "No cards in the household collection are in “Box”.",
      { location: box.id, q: "zzz" } => %(No cards in the household collection match "zzz" in “Box”.)
    }
  end

  def expect_heading_and_title(path, heading, title_text)
    get path

    expect([ text("main h1"), title ]).to eq([ [ heading ], "#{title_text} · Household · Wyrm's Hoard" ])
  end

  it "names the household in the empty and no-match sentences and the search fields (AC-1.1)", :aggregate_failures do
    work_in_the_household_collection
    get collection_path

    expect(empty_sentences).to eq([ "No cards in the household collection yet. Search for a card or add cards by number to start adding. Search cards" ])

    no_match_sentences.to_a.product([ {}, { bulk: 1 } ]).each do |(filters, sentence), mode|
      get collection_path(filters.merge(mode))

      expect([ empty_sentences, search_field ]).to eq([ [ sentence ], [ "Search the household collection" ] * 2 ])
    end
  end

  it "names the household on a card page with and without copies, decks and a wish (AC-1.2)", :aggregate_failures do
    work_in_the_household_collection
    get catalog_entry_path(card)

    expect(text("#copies h2")).to eq([ "Household copies" ])
    expect(text("#copies .c-empty")).to eq([ "The household collection doesn't have this card yet. Add a copy" ])
    expect(text("#in-decks .c-empty")).to eq([ "This card isn't in any of the household collection's decks. Add to deck" ])
    expect(text(".c-wish__onlist")).to be_empty

    create(:lot, account: shared, entry: card, location: create(:deck, account: shared).zone("main"))
    create(:wish, account: shared, entry: card, quantity: 3)
    get catalog_entry_path(card)

    expect(text("#copies h2")).to eq([ "Household copies" ])
    expect(text("#in-decks .c-empty")).to be_empty
    expect(text(".c-wish__onlist")).to eq([ "On the household wishlist: want 3" ])
  end

  it "names the household on the wishlist and its wish pages, titles among them (AC-1.3)", :aggregate_failures do
    work_in_the_household_collection
    get wishes_path

    expect(empty_sentences).to eq([ "The household wishlist lists the cards the household wants. Search for a card and choose Add to wishlist. Search cards" ])

    create(:lot, account: shared, entry: card, quantity: 2)
    create(:wish, account: shared, entry: card, quantity: 3)
    get wishes_path

    expect(text(".c-wish__counts")).to eq([ "Want 3 · The household owns 2" ])
  end

  it "names the household on the wish pages, titles among them (AC-1.3)", :aggregate_failures do
    work_in_the_household_collection
    wish = create(:wish, account: shared, entry: card)
    adding = "Add #{card.identity.name} to the household wishlist"

    expect_heading_and_title(new_catalog_entry_wish_addition_path(card), adding, adding)
    expect_heading_and_title(new_catalog_identity_wish_addition_path(card.identity), adding, adding)
    expect_heading_and_title(edit_wish_path(wish), "Edit the household wish for House Card", "Edit the household wish for House Card")
    expect_heading_and_title(new_wish_removal_path(wish), "Remove House Card from the household wishlist?", "Remove from the household wishlist")
    expect(text(".c-confirm p").sole).to end_with("This removes the wish. It doesn't change the household collection.")
  end

  def confirmation = text(".c-confirm p").sole

  def deck_menu_copy_items = text("main .c-menu__item").grep(/copy/)

  it "says the household collection has no locations or decks yet (AC-1.4)", :aggregate_failures do
    work_in_the_household_collection
    lot = create(:lot, account: shared, entry: card)

    get new_lot_move_path(lot)
    expect(empty_sentences).to eq([ "The household collection has no locations yet. Add a location" ])

    select_everything(member, shared)
    get new_collection_move_path
    expect(flash[:alert]).to eq("The household collection has no locations yet.")

    post collection_move_path, params: { to: "none", **drawn_for_household }
    expect(flash[:alert]).to eq("The household collection has no locations yet.")

    get new_catalog_entry_deck_addition_path(card)
    expect(empty_sentences).to eq([ "The household collection has no decks yet. Add a deck first. New deck" ])
  end

  it "names the household in the removal confirmations of a lot and a selection (AC-1.4)", :aggregate_failures do
    work_in_the_household_collection
    lot = create(:lot, account: shared, entry: card)

    get new_lot_removal_path(lot)
    expect(confirmation).to end_with("This removes the whole lot from the household collection.")

    select_everything(member, shared)
    get new_collection_bulk_removal_path
    expect(confirmation).to eq("This removes 1 item in 1 lot from the household collection. You can undo this right afterwards.")
  end

  it "names the household in the removal confirmations of a deck, a location and a proxy (AC-1.4)", :aggregate_failures do
    work_in_the_household_collection
    deck = create(:deck, account: shared)

    get new_deck_removal_path(deck)
    expect(confirmation).to eq("This removes the deck, and its zones are removed with it. No copy in the household collection is removed or changed.")

    get new_location_removal_path(create(:location, account: shared, name: "Binder"))
    expect(confirmation).to eq("This removes the location from the household collection. No lot or copy in the household collection is removed or changed.")

    proxy = create(:deck_proxy, account: shared, zone: deck.zone("main"), entry: card)
    get new_deck_proxy_removal_path(deck, proxy)
    expect(confirmation).to eq("This removes 1 proxy from this zone. No copy in the household collection is removed or changed.")
  end

  it "says Use a household copy on a deck's row menu, the finish named when there are two (AC-1.5)", :aggregate_failures do
    work_in_the_household_collection
    deck = create(:deck, account: shared)
    create(:deck_proxy, account: shared, zone: deck.zone("main"), entry: card)
    get deck_path(deck)

    expect(deck_menu_copy_items).to eq([ "Use a household copy", "Add a new copy" ])

    create(:deck_proxy, account: shared, zone: deck.zone("main"), entry: card, finish: "foil")
    get deck_path(deck)

    expect(deck_menu_copy_items.grep(/household/)).to contain_exactly("Use a household copy for Foil proxy", "Use a household copy for Nonfoil proxy")
  end

  it "says Use a household copy on its page and that the household doesn't have a proxy's card (AC-1.5)", :aggregate_failures do
    work_in_the_household_collection
    deck = create(:deck, account: shared)
    proxy = create(:deck_proxy, account: shared, zone: deck.zone("main"), entry: card)
    get new_deck_proxy_replacement_path(deck, proxy)

    expect([ title, text("main h1") ]).to eq([ "Use a household copy of House Card · Household · Wyrm's Hoard", [ "Use a household copy of House Card" ] ])
    expect(empty_sentences.sole).to start_with("The household collection has no free copy of House Card to use.")

    get new_deck_zone_proxy_path(deck, "main")

    expect(text("main .c-pagehead__stats")).to eq([ "Choose a printing. A proxy is a card the deck needs that the household collection doesn't have." ])
  end

  it "says Household copies on Add to deck, and refuses a use with no free copy (AC-1.5, AC-2.2)", :aggregate_failures do
    work_in_the_household_collection
    zone = create(:deck, account: shared).zone("main")
    lot = create(:lot, account: shared, entry: card)
    get new_catalog_entry_deck_addition_path(card)

    expect(text("main label.c-check").first).to eq("Household copies (1 free: 1 with no location)")

    lot.destroy!
    post catalog_entry_deck_additions_path(card), params: { zone_id: zone.id, quantity: "1", use: "copies", **drawn_for_household }

    expect(text("#deck_addition_use-error")).to eq([ "The household collection has no free copy of House Card to use." ])
  end

  it "leaves the card page's words in the own collection (AC-3.1)", :aggregate_failures do
    sign_in_as(member)
    get catalog_entry_path(card)

    expect(text("#copies h2")).to eq([ "Your copies" ])
    expect(text("#copies .c-empty")).to eq([ "You don't have this card yet. Add a copy" ])
    expect(text("#in-decks .c-empty")).to eq([ "This card isn't in any of your decks. Add to deck" ])

    create(:wish, account: member.account, entry: card, quantity: 3)
    get catalog_entry_path(card)

    expect(text(".c-wish__onlist")).to eq([ "On your wishlist: want 3" ])
    expect(response.body).not_to include("household wishlist", "Household copies")
  end

  it "leaves the words of moving, removing and proxies in the own collection (AC-3.1)", :aggregate_failures do
    sign_in_as(member)
    lot = create(:lot, account: member.account, entry: card)
    get new_lot_move_path(lot)
    expect(empty_sentences).to eq([ "You have no locations yet. Add a location" ])
    get new_lot_removal_path(lot)
    expect(confirmation).to end_with("This removes the whole lot from your collection.")

    deck = create(:deck, account: member.account)
    proxy = create(:deck_proxy, account: member.account, zone: deck.zone("main"), entry: card)
    get deck_path(deck)
    expect(deck_menu_copy_items).to eq([ "Use my copy", "Add a new copy" ])
    get new_deck_zone_proxy_path(deck, "main")
    expect(text("main .c-pagehead__stats")).to eq([ "Choose a printing. A proxy is a card the deck needs that you don't own." ])
    get new_catalog_entry_deck_addition_path(card)
    expect(text("main label.c-check").first).to eq("My copies (1 free: 1 with no location)")
    expect(response.body).not_to include("household collection", "Household copies")
  end

  it "renders the open catalog's card page for a visitor (AC-3.2)", :aggregate_failures, :public_catalog do
    create(:user)
    get catalog_entry_path(card)

    expect(response).to have_http_status(:ok)
    expect(text("main h1")).to eq([ "House Card" ])
    expect(html.css("#copies, #in-decks, .c-wish__onlist")).to be_empty
    expect(response.body).not_to include("household collection")
  end
end

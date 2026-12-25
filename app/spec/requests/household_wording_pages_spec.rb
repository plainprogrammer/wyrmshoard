require "rails_helper"

# Spec 127 Story 1: the pages of the household collection name it, in the words of spec 123 decision 14, and the own
# collection's and a visitor's read as before (AC-3.1, AC-3.2). The sweep (`household_wording_spec.rb`) covers what a
# filled collection draws; these examples cover the empty states and the exact words.
RSpec.describe "The household collection's words on its pages", type: :request do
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

  it "renders the open catalog's card page for a visitor (AC-3.2)", :aggregate_failures, :public_catalog do
    create(:user)
    get catalog_entry_path(card)

    expect(response).to have_http_status(:ok)
    expect(text("main h1")).to eq([ "House Card" ])
    expect(html.css("#copies, #in-decks, .c-wish__onlist")).to be_empty
    expect(response.body).not_to include("household collection")
  end
end

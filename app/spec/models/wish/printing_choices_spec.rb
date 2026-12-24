require "rails_helper"

# Spec 117 decision 2: the printings a collector may say they got for a wish for any printing.
RSpec.describe Wish::PrintingChoices, type: :model do
  let(:identity) { create(:catalog_identity, name: "Sol Ring") }
  let(:older) { create(:catalog_set, code: "old", released_on: Date.new(2015, 1, 1)) }
  let(:newer) { create(:catalog_set, code: "new", released_on: Date.new(2022, 1, 1)) }

  def printing(set, number, finishes: %w[nonfoil foil], card: identity, **attributes)
    entry = create(:catalog_entry, identity: card, set:, number:, **attributes)
    create(:mtg_printing, entry:, finishes:)
    entry
  end

  def choices(finish: nil, **options)
    described_class.new(wish: create(:wish, account: create(:user).account, identity:, finish:), **options)
  end

  describe "the choices" do
    it "lists every searchable printing newest first for any finish", :aggregate_failures do
      second = printing(older, "2", finishes: %w[foil])
      first = printing(older, "1", finishes: %w[nonfoil])
      latest = printing(newer, "9", finishes: [])
      printing(newer, "10", retired_at: 1.day.ago)
      printing(newer, "11", kind: "token")
      printing(newer, "12", card: create(:catalog_identity))

      list = choices

      expect(list.entries).to eq([ latest, first, second ])
      expect(list.entries.map { it.association(:set).loaded? }).to all(be(true))
      expect(list).to have_attributes(identity:, total_count: 3, set_code: nil, any?: true, sets: [ newer, older ])
    end

    it "keeps to the wish's finish", :aggregate_failures do
      foil = printing(older, "1", finishes: %w[foil])
      printing(newer, "2", finishes: %w[nonfoil])

      list = choices(finish: "foil")

      expect(list.entries).to eq([ foil ])
      expect(list).to have_attributes(total_count: 1, any?: true, sets: [ older ])
    end

    it "has none when no printing comes in the wish's finish", :aggregate_failures do
      printing(older, "1", finishes: %w[nonfoil])

      list = choices(finish: "foil")

      expect(list).to have_attributes(any?: false, total_count: 0, entries: [], sets: [], set_code: nil)
    end
  end

  it "pages by 12 and filters by set", :aggregate_failures do
    in_newer = (1..10).map { printing(newer, it.to_s) }
    in_older = (1..3).map { printing(older, it.to_s) }
    create(:catalog_set, code: "none")

    first_page = choices
    expect(first_page.entries).to eq(in_newer + in_older.first(2))
    expect(first_page.pagination).to have_attributes(total_count: 13, per_page: 12, page: 1, total_pages: 2)
    expect(choices(page: "2").entries).to eq(in_older.last(1))

    filtered = choices(set_code: "old")
    expect(filtered).to have_attributes(set_code: "old", total_count: 3, entries: in_older, sets: [ newer, older ], any?: true)
    expect(filtered.pagination).to have_attributes(total_count: 3, total_pages: 1)

    unlisted = choices(set_code: "none")
    expect(unlisted).to have_attributes(set_code: nil, total_count: 13)
  end

  it "find returns only a choice", :aggregate_failures do
    foil = printing(older, "1", finishes: %w[foil])
    elsewhere = printing(newer, "2", finishes: %w[foil])
    other_card = printing(newer, "3", card: create(:catalog_identity))
    retired = printing(newer, "4", retired_at: 1.day.ago)
    token = printing(newer, "5", kind: "token")
    nonfoil = printing(newer, "6", finishes: %w[nonfoil])

    list = choices(finish: "foil", set_code: "old")

    expect(list.find(foil.external_key)).to eq(foil)
    expect(list.find(elsewhere.external_key)).to eq(elsewhere) # outside the set filter
    [ other_card, retired, token, nonfoil ].each { |entry| expect(list.find(entry.external_key)).to be_nil }
    [ "unknown", "", nil ].each { |key| expect(list.find(key)).to be_nil }
  end
end

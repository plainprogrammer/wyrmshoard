require "rails_helper"

# Spec 137 Story 1 (#570): each lookup of a card's printings reads that card's printings, not every searchable printing of
# the catalog, in both orders an instance can have the indexes in. The plans are of the statements each call site runs.
RSpec.describe "Lookups of a card's printings", type: :model do
  include CatalogEntryPlans

  let(:set) { create(:catalog_set, code: "mom") }
  let(:bolt) { create(:catalog_identity, name: "Lightning Bolt") }
  let(:helix) { create(:catalog_identity, name: "Lightning Helix") }
  let!(:entry) { printing(bolt, "1") }

  before { printing(helix, "2") }

  def printing(identity, number)
    create(:mtg_printing, finishes: %w[nonfoil foil],
      entry: create(:catalog_entry, identity:, name: identity.name, set:, number:)).entry
  end

  def expect_by_card(count, &block)
    plans = card_lookup_plans(&block)

    expect(plans.size).to eq(count)
    expect(plans).to all(match(CatalogEntryPlans::READS_BY_CARD))
  end

  CatalogEntryPlans::ORDERS.each do |order|
    context "with the indexes in the #{order} order" do
      before { order_catalog_entry_indexes(order) }

      it "reads by the card for the card page's count and newest printings (AC-1.1)", :aggregate_failures do
        expect_by_card(2) do
          overview = Catalog::CardOverview.new(account: nil, entry:)
          overview.total_printings
          overview.rows
        end
      end

      it "reads by the card for wishable? (AC-1.3)", :aggregate_failures do
        expect_by_card(1) { bolt.wishable? }
      end

      it "reads by the card for a search's listing, with and without a type and a set (AC-1.4)", :aggregate_failures do
        [ nil, "mtg" ].product([ nil, "mom" ]).each do |collectible_type, set_code|
          expect_by_card(1) { Catalog::Search.new(query: "lightning", set_code:, collectible_type:).groups }
        end
      end

      it "reads by the card for a scanner reading's name candidates (AC-1.5)", :aggregate_failures do
        Catalog::NameIndex.new("mtg").rebuild

        expect_by_card(1) { MTG::Reading.new(name_text: "Lightning Bolt", collector_text: "").resolve }
      end

      it "reads by the card for the scanner's other printings (AC-1.6)", :aggregate_failures do
        expect_by_card(1) { Scanner::OtherPrintings.new(identity: bolt).entries }
      end

      it "reads by the card for the finishes across a card (AC-1.7)", :aggregate_failures do
        expect_by_card(1) { MTG::Collecting.finishes_across(bolt) }
      end

      it "reads by the card for every read of Got it's chooser, with and without a finish and a set (AC-1.8)", :aggregate_failures do
        account = create(:user).account

        [ nil, "foil" ].product([ nil, "mom" ]).each do |finish, set_code|
          wish = build(:wish, account:, identity: bolt, finish:)

          expect_by_card(5) do
            choices = Wish::PrintingChoices.new(wish:, set_code:)
            choices.any?
            choices.sets
            choices.total_count
            choices.entries
            choices.find(entry.external_key)
          end
        end
      end

      it "reads by the card for the wish list's market prices, for 1 card and for 1,000 (AC-1.9)", :aggregate_failures do
        [ 1, 1_000 ].each do |cards|
          wishes = (1..cards).map { Wish.new(identity: Catalog::Identity.new(id: bolt.id + it - 1, collectible_type: "mtg")) }

          expect_by_card(1) { Wish::MarketPrices.read(wishes, currency: "USD") }
        end
      end

      it "reads by the card for the tracked set's wished printings (AC-1.10)", :aggregate_failures do
        create(:wish, identity: bolt)

        expect_by_card(1) { Prices::TrackedPrintings::PARTS[:wished].call("mtg") }
      end
    end
  end
end

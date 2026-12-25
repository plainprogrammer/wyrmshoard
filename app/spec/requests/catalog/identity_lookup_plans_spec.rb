require "rails_helper"

# Spec 137 AC-1.2 (#570): the printings page reads the card's printings by the card, with a set chosen and without, in
# both orders an instance can have the indexes in.
RSpec.describe "Plans of the printings page", type: :request do
  include CatalogEntryPlans

  let(:card) { create(:catalog_identity, name: "Lightning Bolt") }
  let(:set) { create(:catalog_set, code: "mom") }

  before do
    create(:mtg_printing, entry: create(:catalog_entry, identity: card, set:))
    sign_in_as(create(:user))
  end

  CatalogEntryPlans::ORDERS.each do |order|
    context "with the indexes in the #{order} order" do
      before { order_catalog_entry_indexes(order) }

      it "reads by the card for the existence check, the count and the page (AC-1.2)", :aggregate_failures do
        [ {}, { set: "mom" } ].each do |filter|
          plans = card_lookup_plans { get catalog_identity_path(card.external_key), params: filter }

          expect(response).to have_http_status(:ok)
          expect(plans.size).to eq(3)
          expect(plans).to all(match(CatalogEntryPlans::READS_BY_CARD))
        end
      end
    end
  end
end

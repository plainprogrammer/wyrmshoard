require "rails_helper"

RSpec.describe Catalog::Identity, type: :model do
  describe "#wishable? (spec 110 decision 4)" do
    let(:identity) { create(:catalog_identity) }

    it "is true when the card has a printing that can be wished" do
      create(:catalog_entry, identity:)

      expect(identity).to be_wishable
    end

    it "is false with no searchable printing", :aggregate_failures do
      expect(identity).not_to be_wishable
      create(:catalog_entry, :retired, identity:)
      create(:catalog_entry, identity:, kind: "token")
      expect(identity).not_to be_wishable
    end

    it "is false for a type that isn't registered as a collectible and a source", :aggregate_failures, :other_collecting do
      %w[other unregistered].each do |collectible_type|
        card = create(:catalog_identity, collectible_type:)
        create(:catalog_entry, identity: card, collectible_type:)

        expect(card).not_to be_wishable
      end
    end
  end
end

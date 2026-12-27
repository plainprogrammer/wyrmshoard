require "rails_helper"

# Spec 069 decision 1: Magic's answer to the deck page's panel seam.
RSpec.describe MTG::Collecting, type: :model do
  let(:account) { create(:user).account }
  let(:deck) { create(:deck, account:, name: "Izzet Tempo") }

  def zones_of(in_deck) = Deck::Page.new(Deck.includes(:location).find_by!(location_id: in_deck.location_id)).zones

  describe ".deck_shape" do
    it "answers the parts' partial with the figures, the scope line and the fold's facts", :aggregate_failures do
      entry = create(:catalog_entry)
      create(:mtg_printing, entry:)
      create(:mtg_card, identity: entry.identity, mana_value: 1.0)
      create_lot_in_zone(deck, "main", entry:, quantity: 2)

      answer = described_class.deck_shape(zones_of(deck))

      expect(answer.partial).to eq("mtg/deck_shapes/parts")
      expect(answer.figures).to be_a(MTG::DeckShape)
      expect([ answer.scope, answer.facts ]).to eq([ "Main · 2 cards", "Main · 2 cards · average mana value 1.0" ])
    end

    it "carries a mini partial and the average for the panel (spec 173)", :aggregate_failures do
      entry = create(:catalog_entry)
      create(:mtg_printing, entry:)
      create(:mtg_card, identity: entry.identity, mana_value: 3.0)
      create_lot_in_zone(deck, "main", entry:, quantity: 2)
      create(:deck_proxy, zone: deck.zone("main"), account:, entry:, quantity: 1)

      answer = described_class.deck_shape(zones_of(deck))
      mini = Nokogiri::HTML5.fragment(ApplicationController.render(partial: answer.mini, locals: { figures: answer.figures }))

      expect([ answer.mini, answer.average ]).to eq([ "mtg/deck_shapes/mini", "3.0" ])
      expect(mini.at_css(".c-curve.c-curve--mini [role=img]")["aria-label"]).to eq(answer.figures.curve_label)
      expect(mini.css(".c-curve__count").map(&:text)).to eq(%w[0 0 0 3 0 0 0])
      expect(mini.css(".c-curve__owned, .c-curve__proxy").size).to eq(2)
      expect(mini.at_css(".c-curve__avg").text).to eq("solid owned, hatched not yet")
    end

    it "gives no average with no card in the curve, and names borrowed copies in the mini caption (spec 173)", :aggregate_failures do
      expect(described_class.deck_shape(zones_of(deck)).average).to be_nil

      owner = create(:user)
      member = join_household(create(:user, name: "Sam"), of: owner)
      borrowing = create(:deck, account: member.account, name: "Borrowing")
      entry = create(:catalog_entry)
      create(:mtg_printing, entry:)
      create(:mtg_card, identity: entry.identity, mana_value: 1.0)
      lend_to_zone(member, borrowing, "main", entry:, quantity: 2)
      answer = described_class.deck_shape(zones_of(borrowing))
      mini = Nokogiri::HTML5.fragment(ApplicationController.render(partial: answer.mini, locals: { figures: answer.figures }))

      expect(mini.css(".c-curve__borrowed").size).to eq(1)
      expect(mini.at_css(".c-curve__avg").text).to eq("solid owned, outlined borrowed, hatched not yet")
    end

    it "answers nil when no zone is Commander or Main" do
      deck.zone("main").destroy!

      expect(described_class.deck_shape(zones_of(deck))).to be_nil
    end

    it "is what the core seam returns for a Magic deck" do
      expect(Catalog::DeckShape.answer("mtg", zones_of(deck))).to be_a(Catalog::DeckShape::Answer)
    end
  end
end

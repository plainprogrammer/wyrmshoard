require "rails_helper"

RSpec.describe MTG::Collecting, type: :model do
  it "is registered for mtg" do
    expect(Catalog.collecting_for("mtg")).to eq(described_class)
  end

  it "offers the printing's finishes, nonfoil first", :aggregate_failures do
    printing = create(:mtg_printing, finishes: %w[etched foil nonfoil])
    expect(described_class.finishes_for(printing.entry)).to eq(%w[nonfoil foil etched])
    expect(described_class.finishes_for(create(:catalog_entry))).to eq([])
  end

  it "defines the category name, condition scale and special finishes", :aggregate_failures do
    expect(described_class.category_name).to eq("Magic: The Gathering")
    expect(described_class.conditions.values.map(&:last)).to eq(%w[NM LP MP HP DMG])
    expect(described_class.special_finishes).to eq(%w[foil etched])
    expect(described_class.finish_label("glossy")).to eq("Glossy")
  end

  it "orders finishes nonfoil, foil, etched" do
    expect(described_class.finish_order).to eq(%w[nonfoil foil etched])
  end

  describe ".known_finishes (spec 116 decision 5)" do
    it "answers its own finishes with an empty catalog" do
      expect(described_class.known_finishes).to eq(%w[nonfoil foil etched])
    end

    it "adds a finish some printing lists, retired or not" do
      create(:mtg_printing, finishes: %w[glossy foil], entry: create(:catalog_entry, :retired))

      expect(described_class.known_finishes).to eq(%w[nonfoil foil etched glossy])
    end

    it "reads in one statement whatever the printings", :aggregate_failures do
      3.times { create(:mtg_printing, finishes: %w[nonfoil foil]) }
      statements = []
      counter = ->(*, payload) { statements << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }

      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { described_class.known_finishes }

      expect(statements.size).to eq(1)
      expect(statements.first).to start_with('SELECT DISTINCT "mtg_printings"."finishes" FROM')
    end
  end

  describe ".finishes_across (spec 110 decision 7)" do
    let(:identity) { create(:catalog_identity) }

    def printing(finishes, **attributes)
      create(:mtg_printing, finishes:, entry: create(:catalog_entry, identity:, **attributes))
    end

    it "lists the searchable printings' finishes once each, in the collectible's order" do
      printing(%w[foil])
      printing(%w[foil nonfoil])
      printing(%w[etched], retired_at: 1.day.ago)
      printing(%w[etched], kind: "token")
      create(:mtg_printing, finishes: %w[etched]) # another card

      expect(described_class.finishes_across(identity)).to eq(%w[nonfoil foil])
    end

    it "is empty for a card with no searchable printing" do
      printing(%w[foil], retired_at: 1.day.ago)

      expect(described_class.finishes_across(identity)).to eq([])
    end

    it "reads 30 printings' finishes in one query that loads nothing else", :aggregate_failures do
      30.times { printing(%w[nonfoil]) }
      statements = []
      counter = ->(*, payload) { statements << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }

      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { described_class.finishes_across(identity) }

      expect(statements.size).to eq(1)
      expect(statements.first).to start_with('SELECT "mtg_printings"."finishes" FROM')
    end
  end
end

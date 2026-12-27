require "rails_helper"

# Spec 163 decisions 4 and 5: the languages a sitting can be set to, and their words for people.
RSpec.describe Scanner::Languages, type: :model do
  subject(:languages) { described_class.new(vocabulary) { held } }

  let(:vocabulary) { { "en" => [ "English", "en" ], "de" => [ "German", "de" ], "ja" => [ "Japanese", "ja" ], "ph" => [ "Phyrexian", nil ] } }
  let(:held) { %w[ja xx en] }

  it "offers the held languages in the vocabulary's order, a code with no name last (AC-1.1)" do
    expect(languages.offered).to eq(%w[en ja xx])
  end

  it "gives a name and a tag, the code in capitals for one with no name", :aggregate_failures do
    expect([ languages.name("ja"), languages.name("xx") ]).to eq([ "Japanese", "XX" ])
    expect([ languages.tag("ja"), languages.tag("ph"), languages.tag("xx") ]).to eq([ "ja", nil, nil ])
  end

  context "with one held language" do
    let(:held) { %w[en] }

    it "offers a field only when the sitting holds a language (AC-4.1)", :aggregate_failures do
      expect(languages.offer?(nil)).to be(false)
      expect(languages.offer?("ja")).to be(true)
    end

    it "marks the sitting's dropped language and still allows it (AC-4.2, AC-4.3)", :aggregate_failures do
      expect(languages.options("ja")).to eq([ [ "Not set", "" ], [ "English", "en" ], [ "Japanese (not in the catalog)", "ja" ] ])
      expect(languages.allow?("ja", current: "ja")).to be(true)
      expect(languages.allow?("ja", current: nil)).to be(false)
      expect(languages.allow?("", current: "ja")).to be(true)
      expect(languages.allow?("en", current: nil)).to be(true)
    end
  end

  it "reads the held languages once, and not until asked", :aggregate_failures do
    calls = 0
    counted = described_class.new(vocabulary) do
      calls += 1
      held
    end
    counted.name("ja")
    expect(calls).to eq(0)
    counted.offered
    counted.offer?(nil)
    expect(calls).to eq(1)
  end

  it "reads a collectible's vocabulary and its last applied refresh (spec 163, Held languages)", :aggregate_failures do
    expect(described_class.of("mtg").offered).to eq([])
    create(:catalog_refresh_run, languages: "en", finished_at: 2.hours.ago)
    create(:catalog_refresh_run, languages: "en,ja", finished_at: 1.hour.ago)
    create(:catalog_refresh_run, languages: "en,de", status: "failed", finished_at: 1.minute.ago)
    expect(described_class.of("mtg").offered).to eq(%w[en ja])
  end
end

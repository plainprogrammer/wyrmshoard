require "rails_helper"

# Spec 119 decision 7, AC-3.4: the twin rule of spec 101 decision 5 has one home, which the price reader and the tracked
# set both call. What a page shows through it is in `reader_twin_spec.rb`.
RSpec.describe Prices::Twins, type: :model do
  let(:set) { create(:catalog_set) }
  let(:japanese) { create(:catalog_entry, set:, number: "5", language: "ja") }
  let(:english) { create(:catalog_entry, set:, number: "5", language: "en") }

  def statements_of(&block)
    recorder = StatementRecorder.new
    ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS, &block)
    recorder.statements.map(&:sql)
  end

  describe ".reference_language" do
    it "is that of the type's first source, or nil for a type with no source or no reference", :aggregate_failures do
      use_widget_sources

      expect(described_class.reference_language("mtg")).to have_attributes(code: "en", name: "English")
      expect(described_class.reference_language("widgets")).to be_nil
      expect(described_class.reference_language("nothing")).to be_nil
    end
  end

  describe ".find" do
    it "finds the printing of the reference language with the same set, number and kind", :aggregate_failures do
      create(:catalog_entry, set:, number: "5", language: "en", kind: "token")
      create(:catalog_entry, set:, number: "7", language: "en")
      create(:catalog_entry, :retired, set:, number: "5", language: "en")
      first_active = english
      create(:catalog_entry, set:, number: "5", language: "en")

      expect(described_class.find([ japanese ])).to eq(japanese.id => first_active)
    end

    it "counts a retired twin" do
      retired = create(:catalog_entry, :retired, set:, number: "5", language: "en")

      expect(described_class.find([ japanese ])).to eq(japanese.id => retired)
    end

    it "leaves out a printing with no twin, and the cross product of the sets and numbers asked" do
      other = create(:catalog_set)
      seven = create(:catalog_entry, set: other, number: "7", language: "ja")
      create(:catalog_entry, set:, number: "7", language: "en")
      create(:catalog_entry, set: other, number: "5", language: "en")

      expect(described_class.find([ japanese, seven ])).to eq({})
    end

    it "needs no twin for the reference language or a type with no reference", :aggregate_failures do
      use_widget_sources
      entries = [ english, widget_entry("w-ja", set:, number: "5", language: "ja") ]
      found = nil

      expect(count_queries { found = described_class.find(entries) }).to eq(0)
      expect(found).to eq({})
    end

    it "selects only the asked columns", :aggregate_failures do
      entries = [ japanese ]
      english
      found = nil

      statements = statements_of { found = described_class.find(entries, columns: described_class::COLUMNS) }

      expect(statements.sole).not_to match(/"name"|\.\*/)
      expect(found.fetch(japanese.id)).to have_attributes(id: english.id, retired?: false)
    end
  end
end

require "rails_helper"

# Spec 173: the words of a deck's build page.
RSpec.describe DeckBuildsHelper, type: :helper do
  def control(**attributes)
    Deck::Build::Control.new(targets: [], steps: true, fewer: true, more: false, reason: nil, limit: nil, free_place: nil, free_count: 0,
      movable: true, **attributes)
  end

  def limit(count, reason = nil) = Catalog::DeckChecks::Limit.new(count:, reason:)

  describe "#cuts_place_words" do
    it "names the place, or says there is none", :aggregate_failures do
      expect(helper.cuts_place_words(build_stubbed(:location, name: "Bulk box 2"))).to eq("Bulk box 2")
      expect(helper.cuts_place_words(nil)).to eq("no location")
    end
  end

  describe "#build_sentence" do
    it "names the household collection before the full stop, only there", :aggregate_failures do
      allow(helper).to receive(:in_household_collection).and_return("", " in the household collection")

      expect(helper.build_sentence("Moved Shock to Main.")).to eq("Moved Shock to Main.")
      expect(helper.build_sentence("Moved Shock to Main.")).to eq("Moved Shock to Main in the household collection.")
    end
  end

  describe "#build_row_name" do
    it "is the card, its set and its number" do
      entry = create(:catalog_entry, name: "Shock", number: "7", set: create(:catalog_set, code: "abc"))

      expect(helper.build_row_name(entry)).to eq("Shock, ABC · 7")
    end
  end

  describe "#build_reason" do
    let(:entry) { create(:catalog_entry, name: "Shock", number: "7", set: create(:catalog_set, code: "abc")) }

    def reason(**attributes) = helper.build_reason(control(**attributes), entry)

    it "says the limit, or the rules' reason for it", :aggregate_failures do
      expect(reason(reason: :limit, limit: limit(4))).to eq("At the limit of 4 copies.")
      expect(reason(reason: :limit, limit: limit(1))).to eq("At the limit of 1 copy.")
      expect(reason(reason: :limit, limit: limit(1, "restricted to 1"))).to eq("At the limit: restricted to 1.")
    end

    it "says there is no free copy, or that the next one can't be moved", :aggregate_failures do
      expect(reason(reason: :no_copy)).to eq("No free copy of this printing to add.")
      expect(reason(reason: :not_saveable)).to eq("Nothing changed. Shock (ABC · 7) can't be moved until it is edited.")
      expect(reason(more: true)).to be_nil
    end
  end

  describe "#build_free_line" do
    it "names the next copy's place and count while one can be added", :aggregate_failures do
      expect(helper.build_free_line(control(more: true, free_place: "Binder 2", free_count: 2))).to eq("2 free in Binder 2")
      expect(helper.build_free_line(control(more: true, free_count: 1))).to eq("1 free with no location")
      expect(helper.build_free_line(control(free_place: "Binder 2", free_count: 2, reason: :limit))).to be_nil
    end
  end

  it "guards a double tap for half a second" do
    expect(described_class::GUARD_MILLISECONDS).to eq(500)
  end
end

require "rails_helper"

# Spec 127 FR-1: the one choice between a sentence's two readings, by the collection the request works in.
RSpec.describe CollectionWordsHelper, type: :helper do
  after { Current.reset }

  def work_in_household_collection
    _owner, member = household_of_two
    Current.session = member.sessions.create!(shared_collection: true)
  end

  def work_in_own_collection
    _owner, member = household_of_two
    Current.session = member.sessions.create!
  end

  describe "#by_collection" do
    it "gives the household reading in a household collection session" do
      work_in_household_collection

      expect(helper.by_collection("a", "b")).to eq("b")
    end

    it "gives the own reading in the own collection and to a visitor", :aggregate_failures do
      expect(helper.by_collection("a", "b")).to eq("a")
      expect(helper.in_household_collection).to eq("")

      work_in_own_collection

      expect(helper.by_collection("a", "b")).to eq("a")
      expect(helper.in_household_collection).to eq("")
    end
  end

  describe "#household_words?" do
    it "says whether the sentences take the household reading", :aggregate_failures do
      expect(helper.household_words?).to be(false)

      work_in_own_collection

      expect(helper.household_words?).to be(false)

      work_in_household_collection

      expect(helper.household_words?).to be(true)
    end
  end

  describe "#collection_words" do
    it "names the collection a sentence speaks of", :aggregate_failures do
      work_in_own_collection

      expect(helper.collection_words).to eq("your collection")

      work_in_household_collection

      expect(helper.collection_words).to eq("the household collection")
    end
  end

  describe "#wishlist_words" do
    it "names the wishlist a sentence speaks of", :aggregate_failures do
      work_in_own_collection

      expect(helper.wishlist_words).to eq("your wishlist")

      work_in_household_collection

      expect(helper.wishlist_words).to eq("the household wishlist")
    end
  end

  describe "#use_copy_label" do
    it "names whose copy a proxy is swapped for", :aggregate_failures do
      work_in_own_collection

      expect(helper.use_copy_label).to eq("Use my copy")

      work_in_household_collection

      expect(helper.use_copy_label).to eq("Use a household copy")
    end
  end

  describe "#collection_search_label" do
    it "names the collection the search field searches", :aggregate_failures do
      work_in_own_collection

      expect(helper.collection_search_label).to eq("Search your collection")

      work_in_household_collection

      expect(helper.collection_search_label).to eq("Search the household collection")
    end
  end

  describe "#back_to_collection_label" do
    it "names the collection the link goes back to", :aggregate_failures do
      work_in_own_collection

      expect(helper.back_to_collection_label).to eq("Back to your collection")

      work_in_household_collection

      expect(helper.back_to_collection_label).to eq("Back to the household collection")
    end
  end

  describe "#full_lot_message" do
    it "names the collection whose lot is full", :aggregate_failures do
      work_in_own_collection

      expect(helper.full_lot_message).to eq("You already have the most copies one lot can hold (9,999).")

      work_in_household_collection

      expect(helper.full_lot_message).to eq("The household collection already holds the most copies one lot can hold (9,999).")
    end
  end

  describe "#added_to" do
    let(:binder) { create(:location, name: "Binder") }

    it "names the collection, or the location and then the household's", :aggregate_failures do
      work_in_own_collection

      expect([ helper.added_to(nil), helper.added_to(binder) ]).to eq([ "your collection", "Binder" ])

      work_in_household_collection

      expect([ helper.added_to(nil), helper.added_to(binder) ]).to eq([ "the household collection", "Binder in the household collection" ])
    end
  end

  describe "#in_household_collection" do
    it "names the household collection in a household collection session" do
      work_in_household_collection

      expect(helper.in_household_collection).to eq(" in the household collection")
    end
  end

  describe "#now_wants" do
    it "says who now wants, the number delimited", :aggregate_failures do
      work_in_own_collection

      expect(helper.now_wants(1_200)).to eq("You now want 1,200.")

      work_in_household_collection

      expect(helper.now_wants(1_200)).to eq("The household now wants 1,200.")
    end
  end

  describe "#changed_in_collection" do
    it "names the collection a copy changed in", :aggregate_failures do
      work_in_own_collection

      expect(helper.changed_in_collection).to eq("Changed in your collection")

      work_in_household_collection

      expect(helper.changed_in_collection).to eq("Changed in the household collection")
    end
  end
end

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

  describe "#in_household_collection" do
    it "names the household collection in a household collection session" do
      work_in_household_collection

      expect(helper.in_household_collection).to eq(" in the household collection")
    end
  end
end

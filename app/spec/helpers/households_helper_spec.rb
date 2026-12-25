require "rails_helper"

RSpec.describe HouseholdsHelper, type: :helper do
  describe "#leave_sentence (spec 122 decision 5, spec 123 decision 15)" do
    def stays(count = "") = " You will no longer see or change the household collection#{count}, which stays with the household."

    it "counts the reader's own copies, and says none when there are none", :aggregate_failures do
      expect(helper.leave_sentence(0, 0)).to eq("You keep your own collection.#{stays}")
      expect(helper.leave_sentence(1, 0)).to eq("You keep your own collection, 1 copy.#{stays}")
      expect(helper.leave_sentence(1204, 0)).to eq("You keep your own collection, 1,204 copies.#{stays}")
    end

    it "counts the household collection's copies, and leaves the count out when it holds none", :aggregate_failures do
      expect(helper.leave_sentence(0, 1)).to eq("You keep your own collection.#{stays(", 1 copy")}")
      expect(helper.leave_sentence(2, 1312)).to eq("You keep your own collection, 2 copies.#{stays(", 1,312 copies")}")
    end
  end

  describe "#removal_sentence (spec 122 decision 5)" do
    it "says the member keeps their collection, and since when they were in" do
      membership = Membership.new(user: User.new(name: "Sam"), created_at: Time.utc(2026, 12, 12))

      expect(helper.removal_sentence(membership)).to eq("Sam keeps their own collection. " \
        "Sam will no longer see or change the household collection, and nothing in it changes. Sam joined 12 December 2026.")
    end
  end

  describe "#promotion_sentence (spec 130 decision 4)" do
    it "says what a manager can do, that only they can give it up, and since when" do
      membership = Membership.new(user: User.new(name: "Sam"), created_at: Time.utc(2026, 12, 12))

      expect(helper.promotion_sentence(membership)).to eq("A manager can create invitation codes, remove members, " \
        "make other members managers and rename the household. You stay a manager, and only Sam can give up the role. " \
        "Sam joined 12 December 2026.")
    end
  end

  describe "#removed_from_household_sentence (spec 122 decision 7)" do
    it "names the household the person was removed from" do
      expect(helper.removed_from_household_sentence("Ada's household")).to eq("You're no longer in Ada's household.")
    end
  end

  describe "#stranded_household_sentence (spec 120 decision 14)" do
    def sentence(*names) = helper.stranded_household_sentence(User.new(name: "Ada"), names.map { User.new(name: it) })

    it "names one, two, and more", :aggregate_failures do
      expect(sentence("Sam")).to eq("Ada is the only manager of a household with Sam, and a household needs a manager.")
      expect(sentence("Sam", "Noor")).to eq("Ada is the only manager of a household with Sam and Noor, and a household needs a manager.")
      expect(sentence("Sam", "Noor", "Pim")).to include("with Sam, Noor and 1 other, and")
      expect(sentence("Sam", "Noor", "Pim", "Olga", "Bo")).to include("with Sam, Noor and 3 others, and")
    end
  end
end

require "rails_helper"

RSpec.describe HouseholdsHelper, type: :helper do
  describe "#leave_sentence (spec 122 decision 5)" do
    it "counts the reader's own copies, and says none when there are none", :aggregate_failures do
      expect(helper.leave_sentence(0)).to eq("You keep your own collection.")
      expect(helper.leave_sentence(1)).to eq("You keep your own collection, 1 copy.")
      expect(helper.leave_sentence(1204)).to eq("You keep your own collection, 1,204 copies.")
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

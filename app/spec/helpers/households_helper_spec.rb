require "rails_helper"

RSpec.describe HouseholdsHelper, type: :helper do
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

require "rails_helper"

# Spec 174 decision 14 and Stories 2 and 3: the sentences of a plan's printing limit refusing something, whose subject
# follows whether households show for the member.
RSpec.describe EntryLimitHelper, type: :helper do
  def reached(count) = Household::EntryLimit::Reached.new(count:, limits: Household::Plan.find("free").limits, plan_name: "Free")

  context "when households don't show" do
    before { allow(Current).to receive(:households_show?).and_return(false) }

    it "says what was not added, a file that can't be applied and what was not restored, of \"you\"", :aggregate_failures do
      expect(helper.entry_limit_refusal(reached(550))).to eq("Nothing was added. You have 550 different printings, and the Free " \
        "plan takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan.")
      expect(helper.entry_limit_import_refusal(reached(560))).to eq("This file can't be applied: you would have 560 different " \
        "printings, and the Free plan takes no new one past 550. Remove some, or ask whoever runs this site for a larger plan.")
      expect(helper.entry_limit_undo_refusal(reached(1_101))).to eq("Nothing restored. You would have 1,101 different " \
        "printings, and the Free plan takes no new one past 550.")
    end
  end

  context "when households show" do
    before { allow(Current).to receive(:households_show?).and_return(true) }

    it "says the same of \"the household\"", :aggregate_failures do
      expect(helper.entry_limit_refusal(reached(1_200))).to start_with("Nothing was added. The household has 1,200 different printings, and")
      expect(helper.entry_limit_import_refusal(reached(560))).to start_with("This file can't be applied: the household would have 560 different")
      expect(helper.entry_limit_undo_refusal(reached(1_101))).to start_with("Nothing restored. The household would have 1,101 different")
    end
  end
end

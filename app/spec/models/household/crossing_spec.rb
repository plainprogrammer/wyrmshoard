require "rails_helper"

# Spec 139 FR-1, decisions 3 to 5: the one way across the two collections (ADR 0038).
RSpec.describe Household::Crossing, type: :model do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:stamp) { described_class.stamp(shared) }

  def write(to: "shared", stamp: self.stamp, &block) = described_class.write(user: member, to:, stamp:, &block)

  it "yields the own account and the household's in the order of the destination", :aggregate_failures do
    expect(write { |source, destination| [ source, destination ] }).to eq([ member.account, shared ])
    expect(write(to: "personal") { |source, destination| [ source, destination ] }).to eq([ shared, member.account ])
  end

  it "gives one opaque stamp per collection", :aggregate_failures do
    other = household_collection_of(household_of_two(name: "Kit").last)
    expect(described_class.stamp(shared)).to eq(stamp)
    expect(described_class.stamp(other)).not_to eq(stamp)
    expect(stamp).to match(/\A\h{64}\z/)
  end

  it "refuses another household's stamp, none, an altered one and a destination that is neither", :aggregate_failures do
    other = household_collection_of(household_of_two(name: "Kit").last)
    [ { stamp: described_class.stamp(other) }, { stamp: nil }, { stamp: "#{stamp}0" }, { to: "other" } ].each do |wrong|
      expect { write(**wrong) { raise "ran" } }.to raise_error(described_class::Refused)
    end
  end

  it "refuses a user with no household collection" do
    alone = create(:user)
    expect { described_class.write(user: alone, to: "shared", stamp:) { raise "ran" } }.to raise_error(described_class::Refused)
  end

  it "rolls both back when the block raises after writing", :aggregate_failures do
    expect do
      write do |source, destination|
        create(:location, account: destination, name: "Shelf box")
        create(:location, account: source, name: "Blue binder")
        raise "stop"
      end
    end.to raise_error("stop")
    expect([ shared.locations.count, member.account.locations.count ]).to eq([ 0, 0 ])
  end
end

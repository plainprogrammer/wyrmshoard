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
    [ { stamp: described_class.stamp(other) }, { stamp: nil }, { stamp: "#{stamp}0" }, { stamp: [ stamp ] }, { to: "other" } ].each do |wrong|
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

  it "refuses a member removed from the household", :aggregate_failures do
    taken = stamp
    expect(Household::Leaving.new(user: member).leave!).to eq(:left)

    expect { write(stamp: taken) { raise "ran" } }.to raise_error(described_class::Refused)
  end

  # Both reads are inside the block: the lock's own write clears the cache, so a read before the block would prove nothing.
  it "reads past the query cache inside the block", :aggregate_failures do
    lot = create(:lot, account: member.account, quantity: 1)
    taken = stamp

    ActiveRecord::Base.cache do
      write(stamp: taken) do |source, _destination|
        expect(source.lots.find(lot.id).quantity).to eq(1)
        # Written on the raw connection, which clears no query cache.
        ActiveRecord::Base.lease_connection.raw_connection.execute("UPDATE lots SET quantity = 3 WHERE id = ?", [ lot.id ])
        expect(source.lots.find(lot.id).quantity).to eq(3)
      end
    end
  end

  # A transaction that is not joinable is begun deferred, so it holds no write lock until something writes. The records are
  # made before it opens: made inside it, their inserts would take the lock and neither example could fail.
  describe "the write lock", :backup, :committed do
    before { [ member, shared, stamp ] }

    it "holds the write lock inside a transaction begun deferred" do
      sqlite(instance_database) do |other|
        other.busy_timeout = 0

        ActiveRecord::Base.transaction(joinable: false) do
          write { expect { other.execute("BEGIN IMMEDIATE") }.to raise_error(SQLite3::BusyException) }
        end
      end
    end

    it "fails, writing nothing, when the caller's snapshot is stale", :aggregate_failures do
      ran = false

      expect do
        ActiveRecord::Base.transaction(joinable: false) do
          Account.count # takes the snapshot
          # A change of the bytes: an update that leaves them the same writes no page and leaves the snapshot current.
          sqlite(instance_database) { it.execute("UPDATE households SET name = name || ' ' WHERE id = ?", [ shared.household_id ]) }
          write { ran = true }
        end
      end.to raise_error(ActiveRecord::StatementInvalid)
      expect(ran).to be(false)
    end
  end
end

require "rails_helper"

# Spec 174 AC-2.8, FR-1: the gate counts inside the write, holding the write lock, so two adds at once can't both pass the
# ceiling. Two real connections, so the examples commit their rows.
RSpec.describe Household::EntryLimit, :backup, :committed, :hosted, type: :model do
  # A thread on a connection of its own, as another request would be.
  def request = Thread.new { ActiveRecord::Base.connection_pool.with_connection { yield } }

  def add(account_id, entry)
    Lot.add!(account: Account.find(account_id), entry:, finish: "nonfoil")
    :added
  rescue Household::EntryLimit::Reached => error
    error
  end

  # Adds, then keeps the write lock while the other add arrives: a gate outside the write would be passed now.
  def add_and_hold(account_id, entry, added)
    ActiveRecord::Base.transaction do
      add(account_id, entry).tap do
        added << true
        sleep 1
      end
    end
  end

  it "admits one of two different new printings added at once at 549", :aggregate_failures do
    account = create(:user).account
    fill_printings(account, 549)
    first, second = Array.new(2) { create(:mtg_printing).entry }
    added = Queue.new

    holder = request { add_and_hold(account.id, first, added) }
    other = request do
      added.pop
      add(account.id, second)
    end

    expect(holder.value).to eq(:added)
    expect(other.value).to be_a(Household::EntryLimit::Reached).and have_attributes(count: 550)
    expect(Household::EntryCount.live(account.household_id)).to eq(550)
  end
end

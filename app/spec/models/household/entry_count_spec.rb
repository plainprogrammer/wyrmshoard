require "rails_helper"

# Spec 174 Terms and FR-1: a household's count of its different printings.
RSpec.describe Household::EntryCount, type: :model do
  let(:members) { household_of_two }
  let(:owner) { members.first }
  let(:member) { members.last }
  let(:shared) { household_collection_of(owner) }
  let(:household_id) { owner.account.reload.household_id }

  def printing = create(:mtg_printing).entry

  def add(account, entry, **) = Lot.add!(account:, entry:, finish: "nonfoil", **)

  it "counts distinct printings across every account of the household", :aggregate_failures do
    held, other, lent, wished, proxied = Array.new(5) { printing }
    add(owner.account, held, quantity: 7)
    add(owner.account, held, finish: "foil")
    add(member.account, held)
    add(shared, held)
    add(member.account, other)
    create(:wish, account: owner.account, entry: wished)
    create(:deck_proxy, account: member.account, zone: create(:deck, account: member.account).zone("main"), entry: proxied)
    expect(described_class.live(household_id)).to eq(2)

    lot = add(shared, lent, quantity: 2)
    zone = create(:deck, account: member.account, name: "Borrowing Deck").zone("main")
    expect(described_class.live(household_id)).to eq(3)

    Loan::Borrowing.new(household: shared, borrower: member, zone:, picks: [ [ lot, 1 ] ]).call!
    expect([ shared.lots.borrowed.count, described_class.live(household_id) ]).to eq([ 1, 3 ])
  end

  it "says whether a printing is held", :aggregate_failures do
    held, wished, proxied, strangers = Array.new(4) { printing }
    add(member.account, held)
    create(:wish, account: owner.account, entry: wished)
    create(:deck_proxy, account: member.account, zone: create(:deck, account: member.account).zone("main"), entry: proxied)
    add(create(:user).account, strangers)

    expect([ held, wished, proxied, strangers ].map { described_class.holds?(household_id, it.id) }).to eq([ true, false, false, false ])
  end
end

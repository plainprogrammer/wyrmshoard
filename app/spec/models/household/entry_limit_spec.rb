require "rails_helper"

# Spec 174 FR-1, FR-2, AC-2.7 and AC-2.13: the gate every add goes through, asked here through `Lot.add!`.
RSpec.describe Household::EntryLimit, :hosted, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }

  def household_of(owner) = Household.find(Account.find(owner.account_id).household_id)

  def printing = create(:mtg_printing).entry

  def add(entry = printing, to: account, finish: "nonfoil", **) = Lot.add!(account: to, entry:, finish:, **)

  # The refusal the block raises, or nil when it raises none.
  def refusal
    yield
    nil
  rescue Household::EntryLimit::Reached => error
    error
  end

  it "admits a new printing at 500 and 549 and refuses it at 550 and 560", :aggregate_failures do
    fill_printings(account, 500)
    expect(refusal { add }).to be_nil
    fill_printings(account, 48)
    expect([ account.lots.count, refusal { add } ]).to eq([ 549, nil ])

    refused = printing
    expect { expect(refusal { add(refused) }).to have_attributes(count: 550, plan_name: "Free") }.not_to change(Lot, :count)

    fill_printings(account, 10)
    expect { expect(refusal { add(refused) }).to have_attributes(count: 560) }.not_to change(Lot, :count)
    expect(refusal { add(refused) }.limits).to have_attributes(entries: 500, ceiling: 550)
  end

  it "admits a held printing at any count", :aggregate_failures do
    owner, member = household_of_two
    elsewhere = printing
    add(elsewhere, to: member.account)
    held = Catalog::Entry.find(fill_printings(owner.account, 600).first)

    expect do
      expect(refusal { add(held, to: owner.account, finish: "foil") }).to be_nil
      expect(refusal { add(held, to: owner.account, condition: "damaged") }).to be_nil
      expect(refusal { add(held, to: owner.account, price_paid_cents: 250) }).to be_nil
      expect(refusal { add(held, to: owner.account, location: create(:location, account: owner.account)) }).to be_nil
      expect(refusal { add(elsewhere, to: household_collection_of(owner)) }).to be_nil
    end.to change(Lot, :count).by(5)
  end

  it "never refuses a plan without a limit, or a key the registry lacks", :aggregate_failures do
    fill_printings(account, 600)

    %w[family collector family_plus no-such-plan].each do |key|
      household_of(user).update_columns(plan_key: key)
      expect(refusal { add }).to be_nil, "refused on #{key}"
    end
  end

  it "never refuses with hosted mode off, and names no household", :aggregate_failures, hosted: false do
    fill_printings(account, 600)
    entry = printing
    statements = []
    recorder = ->(*, payload) { statements << payload[:sql] }

    ActiveSupport::Notifications.subscribed(recorder, "sql.active_record") { add(entry) }

    expect(account.lots.count).to eq(601)
    expect(statements.grep(/households/i)).to be_empty
  end

  it "never reads the stored count", :aggregate_failures do
    fill_printings(account, 550)
    household_of(user).update_columns(entry_count: 0)
    expect(refusal { add }).to have_attributes(count: 550)

    other = create(:user).account
    fill_printings(other, 10)
    Household.find(other.household_id).update_columns(entry_count: 9999)
    expect(refusal { add(to: other) }).to be_nil
  end

  it "judges the household the account is in now, not the one it was loaded with", :aggregate_failures do
    mover = create(:user)
    loaded = Account.find(mover.account_id)
    fill_printings(account, 550)
    join_household(mover, of: user)

    expect(refusal { add(to: loaded) }).to have_attributes(count: 550)
  end
end

require "rails_helper"

RSpec.describe Account, type: :model do
  it "deletes its lots before its locations, so lots in locations don't block it (spec 032 AC-6.6)", :aggregate_failures do
    user = create(:user)
    account = user.account
    2.times { create(:lot, account:, location: create(:location, account:)) }
    expect { user.destroy! }.not_to raise_error
    expect([ Lot.where(account_id: account.id).count, Location.where(account_id: account.id).count, described_class.exists?(account.id) ]).to eq([ 0, 0, false ])
  end

  it "deletes its decks, their zones and the lots in them with no foreign key failure (spec 062 AC-9.6)", :aggregate_failures do
    user = create(:user)
    account = user.account
    deck = create(:deck, account:)
    create_lot_in_zone(deck, "main")
    create(:lot, account:, location: create(:location, account:))

    expect { user.destroy! }.not_to raise_error
    expect([ Lot, Location, Deck ].map { it.where(account_id: account.id).count }).to eq([ 0, 0, 0 ])
  end

  it "declares lots before locations and decks, then deck proxies, after them (spec 062 AC-9.6, spec 068 AC-8.4)" do
    order = described_class.reflect_on_all_associations(:has_many).map(&:name) & %i[lots locations decks deck_proxies]

    expect(order).to eq(%i[lots locations decks deck_proxies])
  end

  it "deletes its wishes and no other account's (spec 110 AC-6.1)", :aggregate_failures do
    user = create(:user)
    identity = create(:catalog_identity)
    create(:wish, account: user.account, identity:)
    other = create(:wish, identity:)

    user.destroy!

    expect(Wish.pluck(:id)).to eq([ other.id ])
  end

  it "deletes its Got it records and no other account's (spec 117 AC-5.2)", :aggregate_failures do
    mine, other = create_pair(:user)
    records = [ mine, other ].map do |user|
      Wish::Acquisition.create!(session: user.sessions.create!, account: user.account, quantity: 1, wish_data: {})
    end

    mine.destroy!

    expect(Wish::Acquisition.pluck(:id)).to eq([ records.last.id ])
  end

  describe "currency (spec 038)" do
    def default_to(code) = allow(Rails.configuration.x).to receive(:default_currency).and_return(WyrmsHoard::Currency.fetch!(code))

    it "starts a new account at the instance default (AC-3.1, AC-3.2)", :aggregate_failures do
      expect(described_class.new.currency).to eq("USD")
      default_to("EUR")
      expect(described_class.new.currency).to eq("EUR")
    end

    it "accepts only one of the 20 codes, exactly as listed (FR-1)", :aggregate_failures do
      [ "XYZ", "eur", "", nil, "EUR " ].each do |code|
        expect(described_class.new(currency: code).tap(&:validate).errors[:currency]).to eq([ "Choose one of the listed currencies." ])
      end
      expect(build(:account, currency: "SEK")).to be_valid
    end

    it "answers its currency as a unit" do
      expect(described_class.new(currency: "EUR").currency_unit).to eq(WyrmsHoard::Currency::Unit.new(code: "EUR", symbol: "€"))
    end

    it "blames its own column, not the setting, for a code it can't show" do
      expect { described_class.new(currency: "XYZ").currency_unit }.to raise_error(ArgumentError, /\Aaccounts\.currency "XYZ"/)
    end

    it "keeps its currency when the instance default changes (AC-3.3)" do
      account = create(:account)
      default_to("EUR")
      expect(account.reload.currency).to eq("USD")
    end
  end

  describe "household and kind (spec 090)" do
    it "needs a household (decision 8)" do
      expect(described_class.new.tap(&:validate).errors[:household]).to be_present
    end

    it "is personal by default and shared or personal only (AC-2.5)", :aggregate_failures do
      expect(create(:account).kind).to eq("personal")
      expect(build(:account, kind: "other")).not_to be_valid
      expect { described_class.connection.execute("UPDATE accounts SET kind = 'other' WHERE id = #{create(:account).id}") }.to raise_error(ActiveRecord::StatementInvalid, /accounts_kind_known/)
    end
  end

  describe "the household collection (spec 123)" do
    let(:household) { create(:user).membership.household }
    let(:shared) { household.ensure_shared_account! }

    def insert_shared_account(household)
      described_class.connection.execute(described_class.sanitize_sql_array([
        "INSERT INTO accounts (household_id, kind, currency, created_at, updated_at) VALUES (?, 'shared', 'USD', ?, ?)",
        household.id, Time.current, Time.current
      ]))
    end

    it "refuses a second household collection, in the database (AC-1.3)", :aggregate_failures do
      shared

      expect { insert_shared_account(household) }.to raise_error(ActiveRecord::RecordNotUnique)
      expect { insert_shared_account(create(:user).membership.household) }.not_to raise_error
    end

    it "refuses a user on a shared account, and the user with it (AC-1.3)", :aggregate_failures do
      user = create(:user)
      user.account = shared

      expect(user).not_to be_valid
      expect(user.errors[:account]).to be_present
      expect(shared).not_to be_valid
      expect(shared.errors[:user]).to be_present
    end

    it "holds something with a copy, a place, a deck with only a proxy or a wish, and nothing without", :aggregate_failures do
      with_lot, with_place, with_proxy, with_wish, empty = Array.new(5) { create(:user).account }
      create(:lot, account: with_lot)
      create(:location, account: with_place)
      create(:deck_proxy, zone: create(:deck, account: with_proxy).zone("main"))
      create(:wish, account: with_wish)

      expect([ with_lot, with_place, with_proxy, with_wish, empty ].map(&:holds_something?)).to eq([ true, true, true, true, false ])
      expect(described_class.holding_something.ids).to contain_exactly(with_lot.id, with_place.id, with_proxy.id, with_wish.id)
    end

    it "counts what it holds: copies, decks, places and wishes, and no other account's", :aggregate_failures do
      account = shared
      create(:lot, account:, quantity: 3)
      create(:deck, account:)
      create(:location, account:)
      create(:wish, account:, quantity: 4)
      create(:lot, account: create(:user).account, quantity: 5)

      expect(account.holdings).to eq(copies: 3, decks: 1, places: 1, wishes: 1)
      expect(create(:account).holdings).to eq(copies: 0, decks: 0, places: 0, wishes: 0)
    end
  end

  describe "loans (spec 142, AC-6.3)" do
    let(:member) { household_of_two.last }
    let(:loan) { create(:loan, member:) }
    let!(:lot) { create(:lot, account: loan.account, location: loan.location) }

    it "keeps the loan and its copies when the zone or the borrower goes, with the link nulled", :aggregate_failures do
      Location.where(id: loan.zone.parent_id).delete_all # the zone goes with its deck

      expect([ loan.reload.zone_id, loan.borrower_id ]).to eq([ nil, member.id ])

      member.destroy!

      expect(loan.reload.borrower_id).to be_nil
      expect(lot.reload.location_id).to eq(loan.location_id)
    end

    it "nulls both links when the borrower is deleted with their decks", :aggregate_failures do
      member.destroy!

      expect([ loan.reload.zone_id, loan.borrower_id ]).to eq([ nil, nil ])
      expect(lot.reload.quantity).to eq(1)
    end

    it "removes its loans with it, the lots before the loan locations", :aggregate_failures do
      expect { loan.account.destroy! }.not_to raise_error
      expect([ Loan.count, Location.loans.count, Lot.where(id: lot.id).count ]).to eq([ 0, 0, 0 ])
    end
  end
end

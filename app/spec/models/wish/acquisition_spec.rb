require "rails_helper"

# Spec 117 decisions 8 to 10: the Got it record, what is kept so that one Got it can be undone.
RSpec.describe Wish::Acquisition, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:session) { user.sessions.create! }

  def record(owner: user, in_session: session, **attributes)
    described_class.create!(session: in_session, account: owner.account, quantity: 1, wish_data: { "note" => "kept" }, **attributes)
  end

  describe "in the database" do
    it "allows one usable record per session, beside any number of spent ones", :aggregate_failures do
      record

      expect { record }.to raise_error(ActiveRecord::RecordNotUnique)
      expect { 2.times { record(wish_data: nil) } }.not_to raise_error
    end

    it "refuses a quantity outside 1 to 9,999 in the database", :aggregate_failures do
      [ 0, 10_000 ].each do |quantity|
        expect { record(quantity:, wish_data: nil) }.to raise_error(ActiveRecord::StatementInvalid, /wish_acquisitions_quantity_range/)
      end
      expect { record(quantity: 9_999) }.not_to raise_error
    end

    it "clears lot_id and wish_id when the lot or wish is deleted", :aggregate_failures do
      lot = create(:lot, account:)
      wish = create(:wish, account:)
      acquisition = record(lot:, wish:)

      lot.destroy!
      wish.destroy!

      expect(acquisition.reload).to have_attributes(lot_id: nil, wish_id: nil)
      expect(acquisition).to be_usable
    end

    it "goes with its session, which runs no callbacks (spec 117 AC-5.2)", :aggregate_failures do
      record
      expect(session.wish_acquisitions.count).to eq(1)

      Session.where(id: session.id).delete_all

      expect(described_class.count).to eq(0)
    end
  end

  describe ".end_for!" do
    it "spends this account's records and no other's", :aggregate_failures do
      mine = record
      elsewhere = record(in_session: user.sessions.create!)
      other = create(:user)
      theirs = record(owner: other, in_session: other.sessions.create!)

      described_class.end_for!(account)

      expect([ mine, elsewhere ].map { it.reload.usable? }).to eq([ false, false ])
      expect(theirs.reload).to be_usable
    end
  end

  describe ".supersede!" do
    it "spends the session's record and no other session's", :aggregate_failures do
      earlier = record
      elsewhere = record(in_session: user.sessions.create!)

      described_class.supersede!(session)

      expect(earlier.reload).not_to be_usable
      expect(elsewhere.reload).to be_usable
      expect { record }.not_to raise_error
    end
  end

  describe "#spend!" do
    it "leaves the record, unusable and out of .usable", :aggregate_failures do
      acquisition = record

      acquisition.spend!

      expect(acquisition.reload).to have_attributes(wish_data: nil, usable?: false)
      expect(described_class.usable).to be_empty
    end
  end

  describe ".snapshot" do
    it "keeps what the wish was, with its time to the microsecond" do
      entry = create(:mtg_printing).entry
      wish = create(:wish, account:, entry:, finish: "foil", max_price_cents: 400, note: "cube",
        created_at: Time.utc(2026, 1, 2, 3, 4, Rational(5_123_456, 1_000_000)))

      expect(described_class.snapshot(wish.reload)).to eq("catalog_identity_id" => entry.catalog_identity_id, "catalog_entry_id" => entry.id,
        "finish" => "foil", "max_price_cents" => 400, "note" => "cube", "created_at" => "2026-01-02T03:04:05.123456Z")
    end
  end

  describe "an import that writes lots (spec 117 AC-3.8)" do
    it "ends it when the apply clears the working state" do
      acquisition = record

      CollectionImport::WorkingState.clear!(account)

      expect(acquisition.reload).not_to be_usable
    end

    it "ends it when a previewed file is applied", :aggregate_failures do
      acquisition = record
      row = import_row(import_printing, quantity: 3, finish: "nonfoil")
      upload = store_import!(account:, data: import_file(user, [ row ]))

      result = CollectionImport::Apply.new(account:, fingerprint: upload.fingerprint, confirmed: true).call

      expect(result.outcome).to eq(:applied)
      expect(acquisition.reload).not_to be_usable
    end
  end
end

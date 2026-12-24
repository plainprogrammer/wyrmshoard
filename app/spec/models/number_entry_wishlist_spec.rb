require "rails_helper"

# Spec 118: a line that goes to the wish list, added and taken back.
RSpec.describe NumberEntry, type: :model do
  let(:account) { create(:user).account }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }

  def add(quantity: 1, finish: "nonfoil", to: entry, line_key: SecureRandom.hex(16))
    described_class.add!(account:, entry: to, quantity:, finish:, line_key:, destination: "wishlist").line
  end

  def wish(**attributes) = create(:wish, account:, entry:, finish: "nonfoil", **attributes)

  def noted_wish(quantity: 2) = wish(quantity:, max_price_cents: 400, note: "for the binder")

  describe ".destination (decision 2)" do
    it "names the wish list only for its exact word", :aggregate_failures do
      expect(described_class.destination("wishlist")).to eq("wishlist")
      [ nil, "", "collection", "Wishlist", "wishlist ", "wish", [ "wishlist" ] ].each do |value|
        expect(described_class.destination(value)).to eq("collection"), value.inspect
      end
    end
  end

  describe ".add! to the wish list (FR-2)" do
    it "a wish line writes a wish and no lot", :aggregate_failures do
      line = add(quantity: 2)
      expect(account.wishes.sole).to have_attributes(entry:, finish: "nonfoil", quantity: 2, max_price_cents: nil, note: nil)
      expect(account.lots).to be_empty
      expect(line).to have_attributes(wish: account.wishes.sole, lot: nil, to_wishlist?: true)
    end

    it "a wish line ignores the location and takes only its own kind of target", :aggregate_failures do
      line = described_class.add!(account:, entry:, quantity: 1, finish: "nonfoil", line_key: "a" * 32,
        location: create(:location, account:), destination: "wishlist").line
      expect(account.lots).to be_empty
      expect(line).to be_valid

      line.lot = create(:lot, account:, entry:)
      expect(line).not_to be_valid
      expect(line.errors[:lot]).to be_present

      collected = described_class.add!(account:, entry:, quantity: 1, finish: "nonfoil", line_key: "b" * 32).line
      collected.wish = account.wishes.sole
      expect(collected).not_to be_valid
      expect(collected.errors[:wish]).to be_present
    end

    it "merges into the matching wish and keeps its price and note (AC-2.3)", :aggregate_failures do
      existing = noted_wish
      line = add
      expect(account.wishes.sole).to have_attributes(id: existing.id, quantity: 3, max_price_cents: 400, note: "for the binder")
      expect(line.wish).to eq(existing)
    end

    it "leaves an any-printing wish and another finish alone (AC-2.4)", :aggregate_failures do
      others = [
        create(:wish, account:, identity: entry.identity, finish: "nonfoil"),
        create(:wish, account:, entry:, finish: "foil"),
        create(:wish, account:, entry:, finish: nil)
      ]
      before = others.map(&:attributes)
      line = add
      expect(others.map { it.reload.attributes }).to eq(before)
      expect(account.wishes.count).to eq(4)
      expect(line.wish).to have_attributes(entry:, finish: "nonfoil", quantity: 1)
      expect(others).not_to include(line.wish)
    end

    describe "a printing with no finishes (AC-2.5)" do
      let(:plain) { create(:catalog_entry) }

      it "makes a wish with no finish, and the line can be undone", :aggregate_failures do
        line = add(to: plain, finish: nil)
        expect(account.wishes.sole).to have_attributes(entry: plain, finish: nil, quantity: 1)
        expect(line).to be_undoable
      end

      it "merges with the wish for that printing in any finish", :aggregate_failures do
        existing = create(:wish, account:, entry: plain, finish: nil, quantity: 2)
        add(to: plain, finish: nil, quantity: 3)
        expect(account.wishes.sole).to have_attributes(id: existing.id, quantity: 5)
      end
    end

    it "records nothing past 9,999 (AC-2.8)", :aggregate_failures do
      existing = wish(quantity: 9_998)
      expect { add(quantity: 2) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(existing.reload.quantity).to eq(9_998)
      expect(NumberEntry::Line.count).to eq(0)
    end

    # The trigger makes the line's insert fail after Wish.add! has run; the example's transaction rolls it back.
    it "writes the wish and its line together or not at all (FR-2)", :aggregate_failures do
      existing = noted_wish
      ActiveRecord::Base.connection.execute("CREATE TRIGGER fail_line_insert BEFORE INSERT ON number_entry_lines BEGIN SELECT RAISE(ABORT, 'forced'); END")

      expect { add }.to raise_error(ActiveRecord::StatementInvalid, /forced/)
      expect(existing.reload.quantity).to eq(2)
      expect { add(finish: "foil") }.to raise_error(ActiveRecord::StatementInvalid, /forced/)
      expect(account.wishes).to contain_exactly(existing)
      expect(NumberEntry::Line.count).to eq(0)
    end

    it "adds once per line key (AC-2.9)", :aggregate_failures do
      first = described_class.add!(account:, entry:, quantity: 2, finish: "nonfoil", line_key: "a" * 32, destination: "wishlist")
      again = described_class.add!(account:, entry:, quantity: 2, finish: "nonfoil", line_key: "a" * 32, destination: "wishlist")
      expect([ first.replayed, again.replayed ]).to eq([ false, true ])
      expect(again.line).to eq(first.line)
      expect(account.wishes.sole.quantity).to eq(2)
      expect(NumberEntry::Line.count).to eq(1)
    end
  end

  describe "undoing a wish line (decisions 6 and 7)" do
    it "undoing it removes the wish (AC-3.1)", :aggregate_failures do
      line = add
      expect(line.undo!).to be(false)
      expect(account.wishes).to be_empty
      expect(line.reload.undone_at).to be_present
    end

    it "takes back only the line (AC-3.2)", :aggregate_failures do
      existing = noted_wish
      add.undo!
      expect(existing.reload).to have_attributes(quantity: 2, max_price_cents: 400, note: "for the binder")
    end

    it "takes each of two lines in one wish, oldest first (AC-3.3)", :aggregate_failures do
      older = add(quantity: 2)
      newer = add
      older.undo!
      expect(account.wishes.sole.quantity).to eq(1)
      expect(newer.reload).to be_undoable
      newer.undo!
      expect(account.wishes).to be_empty
    end

    it "takes each of two lines in one wish, newest first (AC-3.3)", :aggregate_failures do
      older = add(quantity: 2)
      newer = add
      newer.undo!
      expect(account.wishes.sole.quantity).to eq(2)
      expect(older.reload).to be_undoable
      older.undo!
      expect(account.wishes).to be_empty
    end

    it "refuses a second undo", :aggregate_failures do
      existing = wish(quantity: 5)
      line = add
      line.undo!
      expect { line.undo! }.to raise_error(NumberEntry::Line::NotUndoable)
      expect(existing.reload.quantity).to eq(5)
    end

    describe "a wish edited since the line can't be undone (AC-3.4)" do
      let(:line) { add(quantity: 2) }

      def revise(wanted, **changes)
        wanted.revise!(**{ entry: wanted.entry, finish: wanted.finish, quantity: wanted.quantity, max_price_cents: nil, note: nil }.merge(changes))
      end

      def expect_refused
        before = account.wishes.order(:id).map(&:attributes)
        expect(line.reload).not_to be_undoable
        expect { line.undo! }.to raise_error(NumberEntry::Line::NotUndoable)
        expect(account.wishes.order(:id).map(&:attributes)).to eq(before)
        expect(line.reload.undone_at).to be_nil
      end

      it "when the wish was removed", :aggregate_failures do
        line.wish.destroy!
        expect_refused
      end

      it "when an edit merged it into another", :aggregate_failures do
        line
        survivor = create(:wish, account:, entry:, finish: "foil", quantity: 4)
        revise(line.wish, finish: "foil")
        expect(account.wishes.sole).to eq(survivor)
        expect_refused
      end

      it "when it now names another finish", :aggregate_failures do
        revise(line.wish, finish: "foil")
        expect_refused
      end

      it "when it now names another printing", :aggregate_failures do
        other = create(:mtg_printing, finishes: %w[nonfoil foil], entry: create(:catalog_entry, identity: entry.identity)).entry
        revise(line.wish, entry: other)
        expect_refused
      end

      it "when it now names any printing", :aggregate_failures do
        revise(line.wish, entry: nil)
        expect_refused
      end

      it "when it wants fewer than the line added", :aggregate_failures do
        revise(line.wish, quantity: 1)
        expect_refused
      end

      it "when it is another account's", :aggregate_failures do
        foreign = create(:wish, entry:, finish: "nonfoil", quantity: 2)
        line.update_columns(wish_id: foreign.id) # no route can do this; the check holds anyway (ADR 0017)
        expect(line.reload).not_to be_undoable
        expect { line.undo! }.to raise_error(NumberEntry::Line::NotUndoable)
        expect(foreign.reload.quantity).to eq(2)
      end
    end

    it "takes the line's quantity from a wish that was raised or annotated since (AC-3.5)", :aggregate_failures do
      line = add(quantity: 2)
      line.wish.update!(quantity: 7, note: "raised", max_price_cents: 250)
      line.reload
      expect(line).to be_undoable
      line.undo!
      expect(account.wishes.sole).to have_attributes(quantity: 5, note: "raised", max_price_cents: 250)
    end
  end

  describe "#kept_lines with wish lines" do
    def asked = count_queries { described_class.find_by!(account:).kept_lines.map(&:undoable?) }

    it "lists wish lines without a query per line", :aggregate_failures do
      add
      few = asked
      4.times { add(to: create(:mtg_printing, finishes: %w[nonfoil foil]).entry) }
      expect(asked).to eq(few)
      expect(described_class.find_by!(account:).kept_lines.map(&:undoable?)).to eq([ true ] * 5)
    end
  end
end

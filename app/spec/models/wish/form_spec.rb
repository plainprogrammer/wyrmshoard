require "rails_helper"

RSpec.describe Wish::Form, type: :model do
  let(:account) { create(:user).account }
  let(:identity) { create(:catalog_identity) }
  let(:printing) { printing_with(%w[nonfoil foil]) }

  def printing_with(finishes, identity: self.identity, **attributes)
    create(:mtg_printing, finishes:, entry: create(:catalog_entry, identity:, **attributes)).entry
  end

  def form(**fields) = described_class.new(identity:, **fields)

  def errors_of(field, **fields) = form(**fields).tap(&:validate).errors[field]

  describe "the values it holds" do
    it "starts a new wish at any printing, any finish, quantity 1", :aggregate_failures do
      new_form = form(named_entry: printing)

      expect([ new_form.printing, new_form.finish, new_form.quantity, new_form.price, new_form.note ])
        .to eq([ "any", "", "1", "", "" ])
      expect(new_form).to be_valid
      expect(new_form.wish_attributes).to eq(entry: nil, finish: nil, quantity: 1, max_price_cents: nil, note: nil)
    end

    it "shows a stored wish's values, the price with two decimals" do
      wish = create(:wish, account:, identity:, entry: printing, finish: "foil", quantity: 3, max_price_cents: 400, note: "cube")
      edit = form(wish:, named_entry: printing)

      expect([ edit.printing, edit.finish, edit.quantity, edit.price, edit.note ]).to eq([ "this", "foil", "3", "4.00", "cube" ])
    end

    it "reads \"this\" as the named printing and anything else as any", :aggregate_failures do
      expect(form(named_entry: printing, printing: "this").wish_attributes[:entry]).to eq(printing)
      expect(form(named_entry: printing, printing: "this").printing).to eq("this")
      expect(form(named_entry: printing, printing: "that").printing).to eq("any")
      expect(form(printing: "this").printing).to eq("any")
      expect(form(printing: "this").wish_attributes[:entry]).to be_nil
    end

    it "clears a price and a note sent blank" do
      wish = create(:wish, account:, identity:, max_price_cents: 400, note: "cube")

      expect(form(wish:, price: "", note: "").wish_attributes).to include(max_price_cents: nil, note: nil)
    end

    it "parses what was typed" do
      sent = form(named_entry: printing, printing: "this", finish: "foil", quantity: " 2 ", price: " 4.5 ", note: "cube")

      expect(sent.wish_attributes).to eq(entry: printing, finish: "foil", quantity: 2, max_price_cents: 450, note: "cube")
    end
  end

  describe "finishes" do
    it "refuses a finish the named printing lacks (AC-1.3)" do
      only_nonfoil = printing_with(%w[nonfoil])
      printing_with(%w[foil])

      expect(errors_of(:finish, named_entry: only_nonfoil, printing: "this", finish: "foil"))
        .to eq([ "That printing doesn't come in Foil." ])
    end

    it "refuses a finish no printing of the card has (AC-2.9)" do
      printing

      expect(errors_of(:finish, printing: "any", finish: "etched")).to eq([ "No printing of this card comes in Etched." ])
    end

    it "takes a finish one of the card's printings has, with any printing" do
      printing

      expect(form(finish: "foil")).to be_valid
    end

    it "refuses an unknown finish key", :aggregate_failures do
      expect(errors_of(:finish, finish: "shiny")).to eq([ "Choose one of the listed finishes." ])
      expect(errors_of(:finish, named_entry: printing, printing: "this", finish: "shiny"))
        .to eq([ "Choose one of the listed finishes." ])
    end

    it "takes a finish a printing lists although the collectible's order doesn't (decision 7)", :aggregate_failures do
      odd = printing_with(%w[nonfoil glossy])

      expect(form(finish: "glossy")).to be_valid
      expect(form(named_entry: odd, printing: "this", finish: "glossy")).to be_valid
    end

    it "keeps a stored printing and finish that no longer fit (AC-6.3)", :aggregate_failures do
      retired = printing_with(%w[foil])
      wish = create(:wish, account:, identity:, entry: retired, finish: "foil")
      retired.update!(retired_at: Time.current)
      MTG::Printing.find_by!(catalog_entry_id: retired.id).update!(finishes: %w[nonfoil])

      edit = form(wish: Wish.find(wish.id), quantity: "4")

      expect(edit).to be_valid
      expect(edit.wish_attributes).to include(entry: retired, finish: "foil", quantity: 4)
    end

    it "keeps the stored printing, not the named one, when the edit sends no printing" do
      other = printing_with(%w[nonfoil])
      wish = create(:wish, account:, identity:, entry: printing)

      expect(form(wish:, named_entry: other, quantity: "2").wish_attributes[:entry]).to eq(printing)
    end

    it "checks the finish when the printing changes" do
      retired = printing_with(%w[foil], retired_at: 1.day.ago)
      printing_with(%w[nonfoil])
      wish = create(:wish, account:, identity:, entry: retired, finish: "foil")

      expect(errors_of(:finish, wish:, printing: "any")).to eq([ "No printing of this card comes in Foil." ])
    end

    it "lists the finishes across searchable printings in order, with the wish's own", :aggregate_failures do
      printing_with(%w[foil nonfoil])
      retired = printing_with(%w[etched], retired_at: 1.day.ago)
      expect(form.finish_choices).to eq([ [ "nonfoil", "Nonfoil" ], [ "foil", "Foil" ] ])

      wish = create(:wish, account:, identity:, entry: retired, finish: "etched")
      expect(form(wish:).finish_choices.map(&:first)).to eq(%w[nonfoil foil etched])
    end
  end

  describe "the other fields" do
    it "refuses bad quantities", :aggregate_failures do
      [ "0", "10000", "1.5", "", "two" ].each do |quantity|
        expect(errors_of(:quantity, quantity:)).to eq([ "Enter a number from 1 to 9,999." ]), quantity.inspect
      end
      expect(form(quantity: "9999")).to be_valid
    end

    it "takes a quantity of digits only, with blanks around them", :aggregate_failures do
      [ "1_000", "+5", "0x10", "1 000" ].each do |quantity|
        expect(errors_of(:quantity, quantity:)).to eq([ "Enter a number from 1 to 9,999." ]), quantity.inspect
      end
      expect(form(quantity: " 007 ").tap(&:validate).wish_attributes[:quantity]).to eq(7)
    end

    it "refuses bad prices", :aggregate_failures do
      [ "-1", "1.234", "abc" ].each do |price|
        expect(errors_of(:price, price:)).to eq([ "Price must be a non-negative amount with at most two decimal places." ]), price
      end
      expect(errors_of(:price, price: "100000000")).to eq([ "Price can be at most 99,999,999.99." ])
      expect(form(price: "99999999.99")).to be_valid
      expect(form(price: "99999999.99").wish_attributes[:max_price_cents]).to eq(9_999_999_999)
    end

    it "refuses a 201-character note and takes 200", :aggregate_failures do
      expect(errors_of(:note, note: "a" * 201)).to eq([ "Note must be at most 200 characters." ])
      expect(form(note: "a" * 200)).to be_valid
    end
  end

  describe "#absorb" do
    it "takes the record's errors onto the form's fields", :aggregate_failures do
      wish = Wish.new
      wish.errors.add(:quantity, "too many")
      wish.errors.add(:max_price_cents, "too dear")
      absorbed = form.absorb(wish)

      expect(absorbed.errors[:quantity]).to eq([ "too many" ])
      expect(absorbed.errors[:price]).to eq([ "too dear" ])
    end
  end
end

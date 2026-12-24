require "rails_helper"

# Spec 110: the words the wish pages write a wish in (`WishRow`'s printing line and menu names).
RSpec.describe WishesHelper, type: :helper do
  let(:user) { create(:user) }
  let(:card) { create(:catalog_identity, name: "Sol Ring") }
  let(:entry) do
    set = create(:catalog_set, code: "c21")
    create(:mtg_printing, entry: create(:catalog_entry, identity: card, set:, number: "263"), finishes: %w[nonfoil foil]).entry
  end

  before { Current.session = user.sessions.create! }

  def wish(finish: nil, named: false) = build(:wish, account: user.account, identity: card, entry: (entry if named), finish:)

  describe "#wish_printing_line" do
    it "says any printing and any finish, or the set, number and finish", :aggregate_failures do
      expect(helper.wish_printing_line(wish)).to eq("Any printing · Any finish")
      expect(helper.wish_printing_line(wish(finish: "foil"))).to eq("Any printing · Foil")
      expect(helper.wish_printing_line(wish(named: true))).to eq("C21 · 263 · Any finish")
      expect(helper.wish_printing_line(wish(named: true, finish: "nonfoil"))).to eq("C21 · 263 · Nonfoil")
    end

    it "tags a retired printing after the set and number" do
      entry.update!(retired_at: 1.day.ago)

      expect(helper.wish_printing_line(wish(named: true, finish: "foil"))).to eq('C21 · 263 · <span class="c-tag">Retired</span> · Foil')
    end
  end

  describe "#wish_menu_label" do
    it "names the card, the printing and the finish, any in lower case", :aggregate_failures do
      expect(helper.wish_menu_label(wish, "Sol Ring")).to eq("Actions for Sol Ring, any printing, any finish")
      expect(helper.wish_menu_label(wish(finish: "foil"), "Sol Ring")).to eq("Actions for Sol Ring, any printing, Foil")
      expect(helper.wish_menu_label(wish(named: true), "Sol Ring")).to eq("Actions for Sol Ring, C21 · 263 · any finish")
      expect(helper.wish_menu_label(wish(named: true, finish: "foil"), "Sol Ring")).to eq("Actions for Sol Ring, C21 · 263 · Foil")
    end

    it "leaves Retired out of the name" do
      entry.update!(retired_at: 1.day.ago)

      expect(helper.wish_menu_label(wish(named: true, finish: "foil"), "Sol Ring")).to eq("Actions for Sol Ring, C21 · 263 · Foil")
    end
  end

  describe "#wish_got_printing" do
    it "writes the set and number, the language when not English, and tags a retired printing", :aggregate_failures do
      expect(helper.wish_got_printing(entry)).to eq('<span class="is-data">C21 · 263</span>')
      entry.update!(language: "ja", retired_at: 1.day.ago)
      expect(helper.wish_got_printing(entry)).to eq('<span class="is-data">C21 · 263 · JA</span> · <span class="c-tag">Retired</span>')
    end
  end

  describe "#wish_choices_count" do
    it "counts in the wish's finish, or in printings", :aggregate_failures do # spec 117 AC-2.1
      expect(helper.wish_choices_count(wish(finish: "foil"), 14)).to eq("14 in Foil")
      expect(helper.wish_choices_count(wish, 1)).to eq("1 printing")
      expect(helper.wish_choices_count(wish, 1_200)).to eq("1,200 printings")
    end
  end

  describe "#wish_no_printing_sentence" do
    it "names the finish only when the wish does", :aggregate_failures do # spec 117 AC-2.5
      expect(helper.wish_no_printing_sentence(wish)).to eq("No printing of this card can be added.")
      expect(helper.wish_no_printing_sentence(wish(finish: "foil")))
        .to eq("No printing of this card can be added in Foil. Edit the wish to change its finish.")
    end
  end

  describe "#wish_price" do
    it "writes cents in the account's currency", :aggregate_failures do
      expect(helper.wish_price(400)).to eq("$4.00")
      user.account.update!(currency: "GBP")
      expect(helper.wish_price(9_999_999_999)).to eq("£99,999,999.99")
    end
  end
end

require "rails_helper"

# Spec 174 Story 2: each way of adding one printing answers a Free household's ceiling of 550 in its own place (AC-2.1 to
# AC-2.6), writes nothing when it refuses (FR-2), and leaves the stored count true (AC-5.1). The gate's own rules are
# `spec/models/household/entry_limit_spec.rb`'s.
RSpec.describe "A plan's printing limit, way by way", :hosted, type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:set) { create(:catalog_set, code: "mh3") }
  let(:ways) { %i[add_a_copy quick_add number_entry scanner got_it add_new_copy] }

  before { sign_in_as(user) }

  def html = Nokogiri::HTML5(response.body)

  def status = html.at_css("#status")&.text.to_s.squish

  def refusal(count, subject = "You have")
    "Nothing was added. #{subject} #{count} different printings, and the Free plan takes no new one past 550. Remove some, " \
      "or ask whoever runs this site for a larger plan."
  end

  def printing(number)
    identity = create(:catalog_identity, name: "Card #{number}")
    entry = create(:catalog_entry, set:, number: number.to_s, identity:, name: "Card #{number}")
    create(:mtg_printing, entry:, finishes: %w[nonfoil foil])
    entry
  end

  def turbo = { "Accept" => "text/vnd.turbo-stream.html, text/html" }

  def streamed_to = html.css("turbo-stream").map { it["target"] }

  def streamed(target) = html.at_css("turbo-stream[target=#{target}] template")&.text.to_s.squish

  def add_a_copy(entry, **lot)
    post catalog_entry_lots_path(entry), params: { lot: { quantity: "1", finish: "nonfoil", condition: "", price_paid: "", location_id: "" }.merge(lot) }
  end

  def enter_number(number, **params)
    post collection_number_entry_lines_path,
      params: { type: "mtg", set: "mh3", language: "en", line: { number:, quantity: "1", line_key: SecureRandom.hex(16) }, **params }
  end

  def scan(entry, reading_key: SecureRandom.hex(16))
    post scanner_sitting_entries_path, params: { entry: { printing: entry.external_key, finish: "nonfoil", reading_key: } }, headers: turbo
  end

  def wish_for(entry, quantity: 1) = create(:wish, account:, entry:, finish: "nonfoil", quantity:)

  def got_it(wish)
    post wish_acquisition_path(wish), params: { lot: { quantity: "1", condition: "", price_paid: "" }, shown: Wish::GotIt.shown_for(wish) }
  end

  def proxy_for(entry)
    deck = create(:deck, account:, name: "Deck #{entry.number}")
    create(:deck_proxy, zone: deck.zone("main"), account:, entry:, finish: "nonfoil", quantity: 2)
  end

  def add_new_copy(proxy)
    post deck_proxy_copy_path(proxy.zone.parent.deck, proxy),
      params: { lot: { quantity: "1", finish: "nonfoil", condition: "", price_paid: "" }, shown_quantity: "2" }
  end

  # What the way +name+ needs before it can add +entry+, made now, and the request that adds one copy, to be called.
  def way(name, entry)
    case name
    when :add_a_copy then -> { add_a_copy(entry) }
    when :quick_add then -> { post catalog_entry_quick_add_path(entry) }
    when :number_entry then -> { enter_number(entry.number) }
    when :scanner then -> { scan(entry) }
    when :got_it
      wish = wish_for(entry)
      -> { got_it(wish) }
    when :add_new_copy
      proxy = proxy_for(entry)
      -> { add_new_copy(proxy) }
    end
  end

  # Every row a refused add must leave alone (FR-2).
  def written
    [ Lot, NumberEntry, NumberEntry::Line, Scanner::Sitting, Scanner::SittingEntry, Wish, Wish::Acquisition, Deck::Proxy ]
      .map { it.order(:id).map(&:attributes) }
  end

  def printings_held = Household::EntryCount.live(account.household_id)

  shared_examples "a way of adding that honours the ceiling" do |name, success|
    it "adds a new printing at 500 and at 549", :aggregate_failures do
      fill_printings(account, 500)
      way(name, printing(1)).call
      expect([ response.status, printings_held ]).to eq([ success, 501 ])

      fill_printings(account, 48)
      way(name, printing(2)).call
      expect([ response.status, printings_held ]).to eq([ success, 550 ])
    end

    it "refuses a new printing at 550 with 422 and the sentence, writing nothing", :aggregate_failures do
      fill_printings(account, 550)
      request = way(name, printing(1))
      before = written

      request.call

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(refusal("550"))
      expect(written).to eq(before)
    end

    it "adds a held printing at 600", :aggregate_failures do
      entry = printing(1)
      create(:lot, account:, entry:, finish: "nonfoil")
      fill_printings(account, 599)

      way(name, entry).call

      expect([ response.status, account.lots.where(catalog_entry_id: entry.id).sum(:quantity), printings_held ]).to eq([ success, 2, 600 ])
    end

    it "refuses nothing with hosted mode off", :aggregate_failures, hosted: false do
      Household.where(id: account.household_id).update_all(plan_key: "free")
      fill_printings(account, 600)

      way(name, printing(1)).call

      expect([ response.status, printings_held ]).to eq([ success, 601 ])
    end
  end

  describe("Add a copy") { it_behaves_like "a way of adding that honours the ceiling", :add_a_copy, 303 }

  describe("the quick add") { it_behaves_like "a way of adding that honours the ceiling", :quick_add, 303 }

  describe("number entry") { it_behaves_like "a way of adding that honours the ceiling", :number_entry, 303 }

  describe("the scanner") { it_behaves_like "a way of adding that honours the ceiling", :scanner, 200 }

  describe("Got it") { it_behaves_like "a way of adding that honours the ceiling", :got_it, 303 }

  describe("a proxy's Add a new copy") { it_behaves_like "a way of adding that honours the ceiling", :add_new_copy, 303 }

  describe "where each says it" do
    it "draws the add form again with what was typed", :aggregate_failures do # AC-2.1
      fill_printings(account, 550)

      add_a_copy(printing(1), quantity: "3", finish: "foil", condition: "near_mint", price_paid: "1.25")

      expect(html.at_css("#lot_quantity-error")&.text.to_s.squish).to eq(refusal("550"))
      expect(html.at_css("input[name='lot[quantity]']")["value"]).to eq("3")
      expect(html.at_css("input[name='lot[price_paid]']")["value"]).to eq("1.25")
      expect(html.css("select option[selected]").map { it["value"] }).to include("foil", "near_mint")
    end

    it "says it in the quick add's status line with scripting, and draws nothing else", :aggregate_failures do # AC-2.2
      fill_printings(account, 550)

      post catalog_entry_quick_add_path(printing(1)), headers: turbo

      expect([ response.status, response.media_type ]).to eq([ 422, "text/vnd.turbo-stream.html" ])
      expect([ streamed_to, streamed("status") ]).to eq([ %w[status], refusal("550") ])
    end

    it "draws the card page with the sentence without scripting", :aggregate_failures do # AC-2.2
      fill_printings(account, 550)

      post catalog_entry_quick_add_path(printing(1))

      expect(html.at_css("h1")&.text.to_s.squish).to eq("Card 1")
      expect(status).to eq(refusal("550"))
    end

    it "keeps the scanner's selection open with the sentence", :aggregate_failures do # AC-2.3
      fill_printings(account, 550)

      scan(printing(1))

      expect([ streamed_to, streamed("status") ]).to eq([ %w[status], refusal("550") ])
    end

    it "answers a replayed reading as before at 600", :aggregate_failures do # AC-2.3
      entry = printing(1)
      scan(entry, reading_key: "a" * 32)
      fill_printings(account, 599)

      scan(entry, reading_key: "a" * 32)

      expect(response).to have_http_status(:ok)
      expect(streamed("scanner_added_text")).to eq("Added Card 1 MH3 · 1, nonfoil")
      expect(account.lots.where(catalog_entry_id: entry.id).sum(:quantity)).to eq(1)
    end

    it "opens no sitting for a refused first scan", :aggregate_failures do # AC-2.3
      fill_printings(account, 550)

      scan(printing(1))

      expect([ response.status, Scanner::Sitting.count ]).to eq([ 422, 0 ])
    end

    it "opens no list for a refused first line, and draws the line as typed", :aggregate_failures do # AC-2.4
      fill_printings(account, 550)

      enter_number(printing(17).number)

      expect([ response.status, NumberEntry.count, status ]).to eq([ 422, 0, refusal("550") ])
      expect(html.at_css("#line_number")["value"]).to eq("17")
    end

    it "never refuses a wishlist line", :aggregate_failures do # AC-2.4
      fill_printings(account, 600)

      enter_number(printing(1).number, to: "wishlist")

      expect([ response.status, account.wishes.count, printings_held ]).to eq([ 303, 1, 600 ])
    end

    it "leaves the wish as it was", :aggregate_failures do # AC-2.5
      wish = wish_for(printing(1), quantity: 3)
      fill_printings(account, 550)

      expect { got_it(wish) }.not_to change { wish.reload.attributes }

      expect(html.at_css("#lot_quantity-error")&.text.to_s.squish).to eq(refusal("550"))
      expect(html.at_css("input[name='shown[quantity]']")["value"]).to eq("3")
    end

    it "leaves an earlier Got it undoable", :aggregate_failures do # AC-2.5
      first = printing(1)
      wish = wish_for(first)
      later = wish_for(printing(2))
      fill_printings(account, 549)
      got_it(wish)
      record = account.wish_acquisitions.usable.sole

      got_it(later)
      expect(response).to have_http_status(:unprocessable_content)

      post wish_acquisition_undo_path(record)
      expect([ response.status, account.lots.where(catalog_entry_id: first.id).count, account.wishes.count ]).to eq([ 303, 0, 2 ])
    end

    it "keeps the proxy's count", :aggregate_failures do # AC-2.6
      proxy = proxy_for(printing(1))
      fill_printings(account, 550)

      add_new_copy(proxy)

      expect(html.at_css("#lot_quantity-error")&.text.to_s.squish).to eq(refusal("550"))
      expect([ proxy.reload.quantity, html.at_css("input[name='shown_quantity']")["value"] ]).to eq([ 2, "2" ])
    end

    it "says \"the household has\" when households show", :aggregate_failures do # AC-1.3, decision 14
      join_household(create(:user, name: "Sam"), of: user)
      Household.where(id: account.household_id).update_all(plan_key: "free")
      fill_printings(account, 550)

      post catalog_entry_quick_add_path(printing(1)), params: drawn_for_own

      expect([ response.status, status ]).to eq([ 422, refusal("550", "The household has") ])
    end
  end

  describe "the stored count" do
    def stored = Household.where(id: account.household_id).pick(:entry_count)

    # The request just made answered with +http+ and left the stored count equal to the live one.
    def expect_stored(http, what)
      expect([ response.status, stored ]).to eq([ http, printings_held ]), what.to_s
    end

    it "leaves the stored count equal to the live one after every way, refused or not, and after their undos", :aggregate_failures do # AC-5.1
      fill_printings(account, 544)
      ways.each.with_index(1) do |name, number|
        way(name, printing(number)).call
        expect_stored(name == :scanner ? 200 : 303, name)
      end
      ways.each.with_index(11) do |name, number|
        way(name, printing(number)).call
        expect_stored(422, "#{name} refused")
      end

      post scanner_sitting_entry_undo_path(Scanner::SittingEntry.sole), headers: turbo
      expect_stored(200, "the scanner's undo")
      post collection_number_entry_line_undo_path(NumberEntry::Line.sole)
      expect_stored(303, "number entry's undo")
      post wish_acquisition_undo_path(account.wish_acquisitions.usable.sole)
      expect_stored(303, "Got it's undo")
    end
  end
end

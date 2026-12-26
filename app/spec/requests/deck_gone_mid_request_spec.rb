require "rails_helper"

# Issue #590: a deck removed, or moved to the other collection, after a request looked its zone up and before it writes is a
# 404 with nothing written, for every write that puts something in a zone. The race is made by running the real removal or
# move just before the step that writes.
# rubocop:disable RSpec/MultipleMemoizedHelpers -- the household, its member, their deck, its proxy and the card
RSpec.describe "Writes to a deck that goes mid-request", type: :request do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:account) { member.account }
  let(:entry) { create(:mtg_printing, finishes: %w[nonfoil foil]).entry }
  let!(:deck) { create(:deck, account:, name: "Goblins") }
  let(:zone) { deck.zone("main") }
  let!(:proxy) { create(:deck_proxy, account:, zone:, entry:, finish: "nonfoil", quantity: 2) }

  before { sign_in_as(member) }

  def stamp = Household::Crossing.stamp(shared)

  # Runs +going+ the first time +receiver+ is asked for +method+, then what was asked for.
  def race(receiver, method, going)
    gone = false
    allow(receiver).to receive(method).and_wrap_original do |original, *args, **options, &block|
      unless gone
        gone = true
        going.call
      end
      original.call(*args, **options, &block)
    end
  end

  def state = [ Location, Deck, Lot, Deck::Proxy, Loan ].map { it.order(:id).map(&:attributes) }

  def add_to_deck(use, **extra)
    post catalog_entry_deck_additions_path(entry), params: { zone_id: zone.id, quantity: "1", use:, **drawn_for_own, **extra }
  end

  # Each write: the lot it needs, the step before which the deck goes, and the request.
  {
    "Add to deck, a proxy" => {
      stock: -> { },
      step: -> { [ Deck::Proxy, :parse_quantity ] },
      write: -> { add_to_deck("proxy:nonfoil") }
    },
    "Add to deck, an owned copy" => {
      stock: -> { create(:lot, account:, entry:, finish: "nonfoil") },
      step: -> { [ Lot, :transaction ] },
      write: -> { add_to_deck("copies") }
    },
    "Add to deck, a borrowed copy" => {
      stock: -> { create(:lot, account: shared, entry:, finish: "nonfoil") },
      step: -> { [ Household::Crossing, :write ] },
      write: -> { add_to_deck("household", direction: "shared", household_stamp: stamp) }
    },
    "the deck page's proxy add" => {
      stock: -> { },
      step: -> { [ Deck::Proxy::Addition, :new ] },
      write: -> { post deck_zone_proxies_path(deck, "main"), params: { proxy: { entry: entry.external_key, finish: "nonfoil", quantity: "1" }, **drawn_for_own } }
    },
    "Use my copy" => {
      stock: -> { create(:lot, account:, entry:, finish: "nonfoil") },
      step: -> { [ Deck::Proxy::UseCopies, :new ] },
      write: -> { post deck_proxy_replacement_path(deck, proxy), params: { lots: { account.lots.sole.id => "1" }, shown: { account.lots.sole.id => "1" }, **drawn_for_own } }
    },
    "Use a household copy" => {
      stock: -> { create(:lot, account: shared, entry:, finish: "nonfoil") },
      step: -> { [ Deck::Proxy::BorrowCopies, :new ] },
      write: -> do
        post deck_proxy_borrowing_path(deck, proxy), params: { lots: { shared.lots.sole.id => "1" }, shown: { shared.lots.sole.id => "1" },
          direction: "shared", household_stamp: stamp, **drawn_for_own }
      end
    },
    "Add a new copy" => {
      stock: -> { },
      step: -> { [ Deck::Proxy::AddCopy, :new ] },
      write: -> { post deck_proxy_copy_path(deck, proxy), params: { lot: { quantity: "1", finish: "nonfoil" }, shown_quantity: "2", **drawn_for_own } }
    }
  }.each do |name, write|
    {
      "removed" => -> { deck.remove! },
      "moved to the household collection" => -> { Deck::Crossing.new(user: member, to: "shared", stamp:, deck_id: deck.location_id).call! }
    }.each do |fate, going|
      it "answers 404 for #{name} when the deck is #{fate}, writing nothing more", :aggregate_failures do
        instance_exec(&write[:stock])
        after = nil
        race(*instance_exec(&write[:step]), -> { instance_exec(&going); after = state })

        instance_exec(&write[:write])

        expect(response).to have_http_status(:not_found)
        expect(after).to be_present
        expect(state).to eq(after)
      end
    end
  end
end
# rubocop:enable RSpec/MultipleMemoizedHelpers

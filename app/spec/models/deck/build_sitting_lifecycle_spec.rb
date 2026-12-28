require "rails_helper"

# Spec 173 FR-4: the sitting of build mode ends with its deck, its member and an import apply that writes a lot or a proxy.
RSpec.describe "The life of a build sitting", type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:deck) { create(:deck, account:, name: "Izzet Tempo") }

  def sit(member: user, on: deck) = Deck::BuildSitting.start!(account: on.account, user: member, deck: on)

  describe "with its member" do
    let(:household) { household_of_two }

    def owner = household.first

    def member = household.last

    def shared = household_collection_of(member)

    def shared_deck = @shared_deck ||= create(:deck, account: shared, name: "Goblins")

    it "ends when its member leaves the household, another member's and the member's own staying", :aggregate_failures do
      gone = sit(member:, on: shared_deck)
      kept = [ sit(member: owner, on: shared_deck), sit(member:, on: create(:deck, account: member.account)) ]

      member.discard_working_state_in(shared)

      expect(Deck::BuildSitting.where(id: gone.id)).to be_empty
      expect(Deck::BuildSitting.all).to match_array(kept)
    end

    it "ends when the member is deleted, in every collection", :aggregate_failures do
      sit(member:, on: shared_deck)
      sit(member:, on: create(:deck, account: member.account))
      kept = sit(member: owner, on: shared_deck)

      User.find(member.id).destroy!

      expect(Deck::BuildSitting.all).to eq([ kept ])
    end
  end

  it "ends when the account is deleted" do
    household = user.membership.household.ensure_shared_account!
    sit(on: create(:deck, account: household, name: "Goblins"))

    expect { Account.find(household.id).destroy! }.to change(Deck::BuildSitting, :count).from(1).to(0)
  end

  it "ends when the account is deleted, by the account and not only by the database" do
    association = Account.reflect_on_association(:deck_build_sittings)
    declared = Account.reflect_on_all_associations.map(&:name)

    expect([ association&.options&.dig(:dependent), declared.index(:deck_build_sittings).to_i < declared.index(:lots) ]).to eq([ :delete_all, true ])
  end

  describe "on an import apply" do
    let(:entry) { import_printing }

    before do
      deck
      sit
      sit(member: create(:user))
    end

    def apply_file(data)
      upload = store_import!(account:, data:)
      CollectionImport::Apply.new(account: account.reload, fingerprint: upload.fingerprint, confirmed: true).call
    end

    it "ends every member's when the apply writes a lot", :aggregate_failures do
      result = apply_file(import_file_v4(user, [ import_row(entry, location: nil) ], decks: [ "Izzet Tempo" ]))

      expect(result.outcome).to eq(:applied)
      expect(account.decks.count).to eq(1)
      expect(Deck::BuildSitting.count).to eq(0)
    end

    it "ends every member's when the apply writes only a proxy", :aggregate_failures do
      proxy = { "deck" => "Izzet Tempo", "zone" => "main", "entry" => import_entry(entry), "finish" => nil, "quantity" => 1 }

      result = apply_file(import_file_v4(user, [], decks: [ "Izzet Tempo" ], proxies: [ proxy ]))

      expect(result.outcome).to eq(:applied)
      expect([ account.lots.count, account.deck_proxies.count ]).to eq([ 0, 1 ])
      expect(Deck::BuildSitting.count).to eq(0)
    end

    it "keeps them when the apply writes only a wish", :aggregate_failures do
      result = apply_file(import_file_v5(user, [], decks: [ "Izzet Tempo" ], wishes: [ import_wish(entry) ]))

      expect(result.outcome).to eq(:applied)
      expect(account.wishes.count).to eq(1)
      expect(Deck::BuildSitting.count).to eq(2)
    end
  end

  it "ends when the deck moves to the other collection", :aggregate_failures do
    owner = user
    join_household(create(:user), of: owner)
    shared = household_collection_of(owner)
    sit

    Deck::Crossing.new(user: owner.reload, to: "shared", stamp: Household::Crossing.stamp(shared), deck_id: deck.location_id).call!

    expect(shared.decks.count).to eq(1)
    expect(Deck::BuildSitting.count).to eq(0)
  end
end

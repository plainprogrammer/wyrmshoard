require "rails_helper"

# Spec 127 decision 6: a model's sentence is chosen by its record's account, or by an account it is given, never by the
# request: here with `Current` unset, as in a job. With no account, the own reading.
RSpec.describe "A model's sentences in the household collection", type: :model do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:personal) { member.account }

  before { Current.reset }

  # Each message's two readings: the household account's, then the own one.
  def self.messages = {
    "a bulk move with nowhere to move to" => [ ->(account) { Lot::BulkMove.no_locations_message(account) },
      "The household collection has no locations yet.", "You have no locations yet." ],
    "a deck addition with no free copy" => [ ->(account) { Deck::Addition.no_free_copy_message("Opt", account) },
      "The household collection has no free copy of Opt to use.", "You have no free copy of Opt to use." ],
    "a location that is gone" => [ ->(account) { Location.gone_message(account) },
      "That location isn't one of the household collection's any more. Choose again.",
      "That location isn't one of yours any more. Choose again." ],
    "the limit of places and decks" => [ ->(account) { Location.full_message(account) },
      "The household collection can have at most 500 places and decks together.", "You can have at most 500 places and decks together." ],
    "a location's name that is taken" => [ ->(account) { Location.taken_message("Binder", account) },
      "The household collection already has a location called “Binder”.", "You already have a location called “Binder”." ],
    "a selection with nothing left" => [ ->(account) { BulkSelection.none_left_message(account) },
      "None of the selected items are in the household collection any more.", "None of the selected items are in your collection any more." ],
    "a bulk move with no lot left" => [ ->(account) { Lot::BulkMove::NoLotsLeft.new(account).message },
      "None of the selected items are in the household collection any more.", "None of the selected items are in your collection any more." ]
  }

  describe "names the household for a household account with no request" do
    messages.each do |name, (message, household, own)|
      it "of #{name}", :aggregate_failures do
        expect(message.call(shared)).to eq(household)
        expect(message.call(personal)).to eq(own)
        expect(message.call(nil)).to eq(own)
      end
    end
  end

  describe "a record's error" do
    def lot_location_error(account)
      lot = build(:lot, account:, location: create(:location))
      lot.valid?
      lot.errors[:location]
    end

    def wish_error(account)
      entry = create(:mtg_printing).entry
      create(:wish, account:, entry:, quantity: Wish::MAX_QUANTITY)
      Wish.add!(account:, identity: entry.identity, entry:)
    rescue ActiveRecord::RecordInvalid => error
      error.record.errors[:quantity]
    end

    def location_errors(account)
      create(:location, account:, name: "Binder")
      location = account.locations.new(name: "Binder")
      location.valid?
      location.errors[:name]
    end

    it "names the household for a location that isn't the account's", :aggregate_failures do
      expect(lot_location_error(shared)).to eq([ "isn't one of the household collection's locations" ])
      expect(lot_location_error(personal)).to eq([ "isn't one of your locations" ])
    end

    it "names the household for a wish past 9,999", :aggregate_failures do
      expect(wish_error(shared)).to eq([ "A wish can hold at most 9,999. The household already wants 9,999." ])
      expect(wish_error(personal)).to eq([ "A wish can hold at most 9,999. You already want 9,999." ])
    end

    it "names the household for a location's name that is taken", :aggregate_failures do
      expect(location_errors(shared)).to eq([ "The household collection already has a location called “Binder”." ])
      expect(location_errors(personal)).to eq([ "You already have a location called “Binder”." ])
    end
  end
end

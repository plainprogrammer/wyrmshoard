# Spec 141 Stories 1 to 3: moves a whole deck between the member's own collection and their household's. The confirmation
# reads the deck through `Current.account`; the move reads it inside {Household::Crossing.write}, so {#create} reads no
# record before it and a refusal comes before any 404 of the deck.
#
# @see file:collection-and-lots.md
class Decks::CrossingsController < ApplicationController
  include CrossesCollections
  include FindsDeck

  before_action :set_deck, only: :new # after the includes, so that households that don't show answer before the deck does

  # The confirmation: what the deck holds now, and whether a price paid will be read in another currency (spec 141 decision
  # 4). The move doesn't compare these with what it finds (decision 1).
  def new
    @copies = @deck.holdings.copies
    @proxies = @deck.proxies.sum(:quantity)
    @prices_change_currency = prices_change_currency?
  end

  # Moves the deck and lands on Decks, its own page now belonging to the other collection; a destination that can't take it
  # is the refusal page with the 409 the removal refusals use.
  def create
    crossing = Deck::Crossing.new(user: Current.user, to: params[:direction], stamp: params[:household_stamp], deck_id: params[:deck_id]).call!
    redirect_to decks_path, status: :see_other, notice: moved_line(crossing.name)
  rescue Deck::Crossing::Blocked => blocked
    @blocked = blocked
    render :refused, status: :conflict
  end

  private
    def prices_change_currency?
      Current.account.currency != other_collection.currency &&
        Current.account.lots.where(location_id: @deck.zones.select(:id)).where.not(price_paid_cents: nil).exists?
    end

    # The line names the collection the deck went to (spec 113).
    def moved_line(name) = helpers.by_collection("Moved #{name} to the household collection.", "Moved #{name} to your collection.")
end

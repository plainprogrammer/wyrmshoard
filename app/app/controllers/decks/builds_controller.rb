# Build mode (spec 173): a deck's build page, and "Done", which ends the member's sitting and opens the deck page. Another
# account's deck is a 404 (`FindsDeck`). Reading the page stores nothing.
# @see file:collection-and-lots.md
class Decks::BuildsController < ApplicationController
  include BuildsDeck

  before_action :set_deck

  # The build page, on the zone its address names.
  def show
    render_build
  end

  # "Done". A form and never a link, since no fetch of a link changes state (spec 173 FR-1).
  def destroy
    Deck::BuildSitting.finish!(account: Current.account, user: Current.user, deck: @deck)
    redirect_to deck_path(@deck), status: :see_other
  end

  private
    # The page's own address names the zone as `zone`.
    def view_key = action_name == "show" ? params[:zone].to_s.presence : super
end

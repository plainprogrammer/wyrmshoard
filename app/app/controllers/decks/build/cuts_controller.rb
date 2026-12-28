# Cut on a row of the build page (spec 173).
# @see file:collection-and-lots.md
class Decks::Build::CutsController < ApplicationController
  include BuildsDeck

  before_action :set_deck, :set_card

  def create
    act(Deck::Build::Cut.new(**card_action))
  end
end

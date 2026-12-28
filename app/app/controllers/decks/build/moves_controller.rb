# A move button on a row of the build page (spec 173): `to` is the key of a zone of the deck, any other a 404.
# @see file:collection-and-lots.md
class Decks::Build::MovesController < ApplicationController
  include BuildsDeck

  before_action :set_deck, :set_card

  def create
    act(Deck::Build::Move.new(to: @deck.zone(params.expect(:to)), **card_action))
  end
end

# The stepper of a row of the build page (spec 173): a copy is one more (`create`) or one fewer (`destroy`). A row that
# has no stepper is a 404.
# @see file:collection-and-lots.md
class Decks::Build::CopiesController < ApplicationController
  include BuildsDeck

  before_action :set_deck, :set_card

  def create
    act(Deck::Build::More.new(**card_action))
  end

  def destroy
    act(Deck::Build::Fewer.new(**card_action))
  end
end

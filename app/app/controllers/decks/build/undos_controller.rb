# "Undo" on the build page (spec 173): `number` says which action the page offered to undo. It is not named `action`, which
# the route's own parameter would replace.
# @see file:collection-and-lots.md
class Decks::Build::UndosController < ApplicationController
  include BuildsDeck

  before_action :set_deck

  def create
    act(Deck::Build::Undo.new(account: Current.account, user: Current.user, deck: @deck, number: params[:number]))
  end
end

# Where a sitting's cut copies go (spec 173 AC-2.11): the picker of the collection's places and "no location", and its
# save. A zone, a deck or another account's id is a 404, as a place removed while the picker was open is.
# @see file:collection-and-lots.md
class Decks::Build::CutsPlacesController < ApplicationController
  include BuildsDeck

  before_action :set_deck

  # The picker, with the sitting's place selected. Reads only.
  def show
    @places = Current.account.locations.places.ordered.to_a
    @chosen = Deck::BuildSitting.of(account: Current.account, user: Current.user, deck: @deck)&.cuts_location_id
    @view = view_key
  end

  # Saves the place, which starts the sitting when there is none.
  def update
    Deck::BuildSitting.transaction do
      Deck::BuildSitting.choose!(account: Current.account, user: Current.user, deck: @deck, location: chosen_place)
    end
    redirect_to_build
  end

  private
    # nil for "no location". Only a place: `find_by!` on the account's places finds no zone, deck or loan. Text is checked
    # before it is cast, as `find` would read "12abc" as 12.
    def chosen_place
      id = params.fetch(:location_id).to_s
      return if id.blank?
      raise ActiveRecord::RecordNotFound, "not a location id" unless id.match?(Location::ID_TEXT)

      Current.account.locations.places.find(id)
    end
end

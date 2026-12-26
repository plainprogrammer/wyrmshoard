# Spec 142 Story 5: "Return to the household…", the page that gives back the copies borrowed of one printing in one zone of
# one's own deck. It is a page of the member's own collection that crosses: 404 while households don't show and in the
# household collection. {Deck::Return} finds the deck, the zone and the lots, inside its write on a POST, so a refused crossing
# comes before any 404 of a record.
# @see file:collection-and-lots.md
class Decks::ReturnsController < ApplicationController
  include CrossesCollections

  before_action :refuse_the_household_collection

  # The borrowed lots of the printing in the zone, each with a number field prefilled with all of it; 404 with none.
  def new
    @deck_return = deck_return
    raise ActiveRecord::RecordNotFound, "nothing borrowed there" if @deck_return.rows.empty?
  end

  # Returns the copies typed (one crossing), or shows the page again with the sentences (422).
  def create
    @deck_return = deck_return(stamp: params[:household_stamp], **submitted)
    return render(:new, status: :unprocessable_content) unless @deck_return.save

    entry = @deck_return.rows.first.lot.entry
    redirect_to deck_path(@deck_return.deck), status: :see_other,
      notice: "Returned #{helpers.number_with_delimiter(@deck_return.count)} × #{entry.name} (#{helpers.set_number(entry)}) " \
              "to the household collection."
  end

  private
    def refuse_the_household_collection
      raise ActiveRecord::RecordNotFound, "the household collection returns by Mark returned" if Current.account.shared?
    end

    def deck_return(stamp: nil, typed: {}, shown: {})
      Deck::Return.new(user: Current.user, stamp:, typed:, shown:, deck_id: params[:deck_id], zone: params[:zone], entry_key: params[:entry])
    end

    # The two hashes the page posts: lot id => text. Any other parameter is never read.
    def submitted
      posted = params.permit(lots: {}, shown: {})
      { typed: posted[:lots], shown: posted[:shown] }
    end
end

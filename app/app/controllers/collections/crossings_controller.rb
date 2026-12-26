# Spec 140 Stories 2 to 5: moves every copy of the selected lots into the other collection of the member's pair, from its
# own page. A bulk action like "Move to…": the page's ticks were recorded first, and every answer returns to the bulk
# table it came from. {CrossesCollections} is included before {BulkSelected}, so that where households don't show the
# answer is a 404 before the selection is asked about (decision 12). The send reads no lot before the crossing, which
# reads the selection itself; a refusal counts it again to draw the page.
class Collections::CrossingsController < ApplicationController
  include CrossesCollections
  include BulkSelected

  def new
    set_page
    flash.now[:alert] = Lot::BulkCrossing.too_many(@counted.lots).message if @over_limit
  end

  def create
    fields = params.expect(move: %i[location_id])
    @location_id = fields[:location_id]
    result = Lot::BulkCrossing.new(user: Current.user, session: Current.session, to: params[:direction], stamp: params[:household_stamp],
      location_id: @location_id, counted: params[:counted].to_s).call!
    # A second write, after the crossing: nothing is selected then, as after Remove (spec 140 decision 10).
    @selection&.restart!(query: @selection.query, sort: @selection.sort, location: @selection.location_filter)
    redirect_to @bulk_path, status: :see_other, notice: helpers.crossed_message(result)
  rescue Lot::BulkMove::NoLotsLeft, Lot::BulkCrossing::TooMany, Lot::BulkCrossing::Changed => error
    refuse(error.message)
  rescue Lot::BulkCrossing::Unsaveable => error
    refuse(helpers.unsaveable_message(error.lot))
  rescue Lot::CapExceeded => error
    refuse(helpers.over_cap_message("Nothing moved.", error.lot))
  end

  private
    # What the page shows: the selection as it is now, which its form carries back, and the destination's places.
    def set_page
      @counted = Lot::BulkCrossing.count(@selection&.lots || Lot.none)
      @over_limit = @counted.lots > Lot::BulkCrossing::LIMIT
      @choices = Location::Choices.new(other_collection)
    end

    # Every refusal redraws the page with 422 and a fresh count, and keeps the selection and the chosen place.
    def refuse(sentence)
      set_page
      flash.now[:alert] = sentence
      render :new, status: :unprocessable_content
    end
end

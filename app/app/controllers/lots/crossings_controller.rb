# Spec 139 Stories 1 to 3: moves some or all of one lot's copies between the member's own collection and their household's.
# The page reads the lot through `Current.account`; the move reads it inside {Household::Crossing.write}, so {#create}
# reads no lot before it, and reads one only to draw a refused form again.
class Lots::CrossingsController < ApplicationController
  include CrossesCollections

  def new
    @lot = find_lot
    @move = Lot::Crossing.new(user: Current.user, to: other_kind, stamp: nil, lot_id: @lot.id, copies: @lot.quantity.to_s)
    set_choices
  end

  def create
    fields = params.expect(move: %i[copies location_id])
    @move = Lot::Crossing.new(user: Current.user, to: params[:direction], stamp: params[:household_stamp], lot_id: params[:lot_id],
      location_id: fields[:location_id], copies: fields[:copies].to_s, # an absent field is blank and refused, never "all"
      shown_quantity: params[:shown_quantity], shown_location: params[:shown_location])
    @move.call!
    redirect_to catalog_entry_path(@move.lot.entry, **card_params), status: :see_other, notice: moved_line(@move)
  rescue ActiveRecord::RecordInvalid
    @lot = find_lot
    set_choices
    render :new, status: :unprocessable_content
  end

  private
    def find_lot = Current.account.lots.not_borrowed.includes({ location: :parent }, entry: :set).find(params[:lot_id])

    # The picker offers the destination's places and zones only (spec 139 AC-1.2).
    def set_choices = @choices = Location::Choices.new(other_collection)

    # The line names the collection the copies went to (spec 113), the place there, and what stayed behind.
    def moved_line(move)
      to, from = [ "the household collection", "your collection" ]
      to, from = from, to if move.to == "personal"
      line = "Moved #{move.count.to_fs(:delimited)} × #{move.lot.entry.name} (#{helpers.set_number(move.lot.entry)}) to #{to}"
      line = "#{line}, #{move.place.label}" if move.place
      line = "#{line}, and #{move.remaining.to_fs(:delimited)} #{move.remaining == 1 ? "is" : "are"} still in #{from}" if move.remaining.positive?
      "#{line}."
    end
end

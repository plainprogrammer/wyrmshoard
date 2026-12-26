# Spec 142 Story 5: "Mark returned", on a lot of the household collection that is lent to a member; any member may. The lot
# is looked up among the working collection's borrowed lots, so any other is a 404, and an own collection has none.
class Lots::ReturnsController < ApplicationController
  def new
    @lot = find_lot
    @return = Lot::Return.new(account: Current.account, lot_id: @lot.id, copies: @lot.quantity.to_s)
  end

  def create
    @return = Lot::Return.new(account: Current.account, lot_id: params[:lot_id],
      copies: params.expect(return: %i[copies])[:copies].to_s, # an absent field is blank and refused, never "all"
      shown_quantity: params[:shown_quantity])
    @return.call!
    redirect_to catalog_entry_path(@return.lot.entry, **card_params), status: :see_other, notice: returned_line(@return)
  rescue ActiveRecord::RecordInvalid
    @lot = find_lot
    render :new, status: :unprocessable_content
  end

  private
    def find_lot = Current.account.lots.borrowed.includes(:location, entry: :set).find(params[:lot_id])

    def returned_line(form)
      entry = form.lot.entry
      "Returned #{form.count.to_fs(:delimited)} × #{entry.name} (#{helpers.set_number(entry)}) to the household collection."
    end
end

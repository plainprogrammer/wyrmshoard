# The no-script confirmation page for removing a lot (spec 004 AC-10.5).
class Lots::RemovalsController < ApplicationController
  def new
    @lot = Current.account.lots.not_borrowed.includes(entry: :set).find(params[:lot_id]) # a borrowed lot is closed (spec 142)
  end
end

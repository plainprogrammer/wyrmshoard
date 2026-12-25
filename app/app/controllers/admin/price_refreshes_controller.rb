# The price refresh log (spec 132): the daily price refresh's runs, newest first, for an admin to read. It only reads:
# nothing here starts, changes or removes a run.
class Admin::PriceRefreshesController < ApplicationController
  include AdminOnly

  def index
    @log = Prices::RunLog.new(page: params[:page])
  end
end

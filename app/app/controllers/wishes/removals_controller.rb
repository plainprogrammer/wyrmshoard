# The confirmation before a wish is removed (spec 110 AC-4.3); `WishesController#destroy` does it. Another account's wish is a
# 404.
class Wishes::RemovalsController < ApplicationController
  def new
    @wish = Current.account.wishes.includes(:identity, entry: :set).find(params[:wish_id])
    @back_path = safe_return_to(wishes_path)
  end
end

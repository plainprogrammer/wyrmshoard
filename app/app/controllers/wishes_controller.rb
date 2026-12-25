# The signed-in collector's wish list (spec 110): the list, editing a wish and removing one. Every wish is loaded through
# `Current.account`, so another account's is a 404; nothing in a request names an account or a card.
#
# The printing an edit's "This printing" names travels in the address as `printing=<external_key>`, never in a field, and is
# only the wish's own printing or one of its card that can be wished (spec 110 FR-2).
#
# @see file:collection-and-lots.md
class WishesController < ApplicationController
  include PriceViewing

  before_action :set_wish, :set_back_path, only: %i[edit update destroy]
  before_action :set_named_entry, only: %i[edit update]

  # Loaded here, not by the view, so no price is read while the page renders (spec 124 FR-2).
  def index
    @listing = Wish::List.new(account: Current.account, currency: price_currency, query: params[:q], sort: params[:sort], page: params[:page]).load
  end

  def edit
    @form = Wish::Form.new(identity: @card, named_entry: @named_entry, wish: @wish)
  end

  def update
    @form = Wish::Form.new(**wish_params, identity: @card, named_entry: @named_entry, wish: @wish)
    return render(:edit, status: :unprocessable_content) unless @form.valid?

    saved = @wish.revise!(**@form.wish_attributes)
    redirect_to @back_path, status: :see_other, notice: saved == @wish ? saved_notice(saved) : helpers.now_wants(saved.quantity)
  rescue ActiveRecord::RecordInvalid
    @form.absorb(@wish)
    @wish.reload # the page shows the stored wish's name and finishes, not the refused ones
    render :edit, status: :unprocessable_content
  end

  def destroy
    @wish.destroy!
    redirect_to @back_path, status: :see_other, notice: "Removed #{@wish.card_name} from #{helpers.by_collection("your wishlist", "the household wishlist")}."
  end

  private
    def saved_notice(wish) = helpers.by_collection("Saved your wish for #{wish.card_name}.", "Saved the household wish for #{wish.card_name}.")

    # The card is the printing's present one for a printing wish: a source may have moved it since the wish was written.
    def set_wish
      @wish = Current.account.wishes.includes(:identity, entry: %i[set identity]).find(params[:id])
      @card = @wish.entry&.identity || @wish.identity
    end

    def set_back_path = @back_path = safe_return_to(wishes_path)

    # With no `printing` in the address: the wish's own, else the card's shown printing when it can be wished.
    def set_named_entry
      @named_entry = params.key?(:printing) ? named_printing(params[:printing].to_s) : default_printing
    end

    def named_printing(key)
      return @wish.entry if @wish.entry&.external_key == key

      @card.entries.includes(:set).find_by!(external_key: key).tap { raise ActiveRecord::RecordNotFound unless it.wishable? }
    end

    def default_printing = @wish.entry || Wish::ShownPrintings.for([ @card.id ])[@card.id]&.then { it if it.wishable? }

    # The form's five fields and no other.
    def wish_params = params.permit(wish: %i[printing finish quantity price note])[:wish].to_h.symbolize_keys
end

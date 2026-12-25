# "Add to wishlist" from a card page or a card's printings page (spec 110 Stories 2 and 5). The card and the printing come
# from the address only, never from a field. A card page names a printing, which must be one a collector can wish for
# (`Catalog::Entry#wishable?`); a printings page names the card alone (`Catalog::Identity#wishable?`), so its wish is for any
# printing (decision 3). Else 404. A wish that matches one on the list takes the quantity (`Wish.add!`). Signed-out visitors
# are sent to sign in by the application controller: these pages are not part of the open catalog.
# @see file:collection-and-lots.md
class WishAdditionsController < ApplicationController
  include CardContext

  before_action :set_target

  # The form: any printing, any finish, one copy.
  def new
    @form = Wish::Form.new(identity: @identity, named_entry: @entry)
  end

  # Adds or merges and goes back to the page it came from with a notice, or renders the form again with a 422 and the sentences.
  def create
    @form = Wish::Form.new(**wish_params, identity: @identity, named_entry: @entry)
    return render(:new, status: :unprocessable_content) unless @form.valid?

    wish = Wish.add!(account: Current.account, identity: @identity, **@form.wish_attributes)
    redirect_to @back_path, status: :see_other, notice: notice_for(wish)
  rescue ActiveRecord::RecordInvalid => error
    @form.absorb(error.record) # a sum over 9,999, which only the merge can know
    render :new, status: :unprocessable_content
  end

  private
    # `@identity` is the card the wish is for and `@entry` the printing "This printing" names, nil from a printings page.
    # `@back_path` is where the collector goes back to and `@create_path` where the form is sent. The route is read from the
    # path alone, so a query can't turn one page's address into the other's.
    def set_target
      request.path_parameters.key?(:entry_external_key) ? target_printing : target_card
    end

    def target_printing
      @entry = Catalog::Entry.includes(:set, :identity).find_by!(external_key: request.path_parameters[:entry_external_key])
      raise ActiveRecord::RecordNotFound, "not a printing to wish for" unless @entry.wishable?

      @identity = @entry.identity
      @back_path = catalog_entry_path(@entry, **card_params)
      @create_path = catalog_entry_wish_additions_path(@entry, **card_params)
    end

    # A printings page carries its own address (its set filter and page) as `return_to`, followed only on this instance.
    def target_card
      @identity = Catalog::Identity.find_by!(external_key: request.path_parameters[:identity_external_key])
      raise ActiveRecord::RecordNotFound, "no printing to wish for" unless @identity.wishable?

      @back_path = safe_return_to(catalog_identity_path(@identity))
      @create_path = catalog_identity_wish_additions_path(@identity, **lot_return_params)
    end

    # The form's five fields and no other.
    def wish_params = params.permit(wish: %i[printing finish quantity price note])[:wish].to_h.symbolize_keys

    def notice_for(wish)
      return helpers.now_wants(wish.quantity) unless wish.previously_new_record?

      "Added #{wish.card_name} to #{helpers.by_collection("your wishlist", "the household wishlist")}."
    end
end

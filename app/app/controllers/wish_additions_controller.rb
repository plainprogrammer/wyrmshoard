# "Add to wishlist" from a card page (spec 110 Stories 2 and 5). The card and the printing come from the address only, never
# from a field, and the printing must be one a collector can wish for (`Catalog::Entry#wishable?`), else 404. A wish that
# matches one on the list takes the quantity (`Wish.add!`). Signed-out visitors are sent to sign in by the application
# controller: these pages are not part of the open catalog.
# @see file:collection-and-lots.md
class WishAdditionsController < ApplicationController
  include CardContext

  before_action :set_target

  # The form: any printing, any finish, one copy.
  def new
    @form = Wish::Form.new(identity: @identity, named_entry: @entry)
  end

  # Adds or merges and goes back to the card page with a notice, or renders the form again with a 422 and the sentences.
  def create
    @form = Wish::Form.new(**wish_params, identity: @identity, named_entry: @entry)
    return render(:new, status: :unprocessable_content) unless @form.valid?

    wish = Wish.add!(account: Current.account, identity: @identity, **@form.wish_attributes)
    redirect_to catalog_entry_path(@entry, **card_params), status: :see_other, notice: notice_for(wish)
  rescue ActiveRecord::RecordInvalid => error
    @form.absorb(error.record) # a sum over 9,999, which only the merge can know
    render :new, status: :unprocessable_content
  end

  private
    # `@identity` is the card the wish is for and `@entry` the printing "This printing" names.
    def set_target
      @entry = Catalog::Entry.includes(:set, :identity).find_by!(external_key: params[:entry_external_key])
      raise ActiveRecord::RecordNotFound, "not a printing to wish for" unless @entry.wishable?

      @identity = @entry.identity
    end

    # The form's five fields and no other.
    def wish_params = params.permit(wish: %i[printing finish quantity price note])[:wish].to_h.symbolize_keys

    def notice_for(wish)
      return "Added #{wish.card_name} to your wishlist." if wish.previously_new_record?

      "You now want #{wish.quantity.to_fs(:delimited)}."
    end
end

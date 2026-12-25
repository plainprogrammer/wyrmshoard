# Spec 071: "Add to deck" from the card page. The printing is found by its key and must be one a collector can add to a deck
# (`Catalog::Entry#deck_addable?`: live, a card, its type registered), else 404; the zone and the lots go through
# `Current.account` (`Deck::Addition`). One choice writes across: borrowing from the household collection (spec 142 Story 1),
# whose form says `direction=shared` and the household it was drawn in. Signed-out visitors are sent to sign in by the
# application controller: this page is not part of the open catalog.
# @see file:collection-and-lots.md
class DeckAdditionsController < ApplicationController
  before_action :set_entry

  # A zone removed while the form was open: the foreign key refused the proxy path's insert. This is that path's backstop; the
  # take's own lookup of the zone raises `RecordNotFound` itself and never reaches this handler.
  rescue_from(ActiveRecord::InvalidForeignKey) { raise ActiveRecord::RecordNotFound }
  # A borrow the crossing refused: a member who has left, or a page drawn for another household.
  rescue_from Household::Crossing::Refused do
    redirect_to collection_landing(request.fullpath, account: Current.account), status: :see_other, alert: DrawnForCollection::RELOAD
  end

  # The form, with nothing chosen but what the page itself decides (`Deck::Addition#chosen`).
  def new
    @addition = build
  end

  # Writes the move, the borrow or the proxy; 303 to the card page with a notice, or the form again with a 422 and the
  # sentences. A borrow that doesn't say it goes to the household collection is a 404, as every crossing is.
  def create
    raise ActiveRecord::RecordNotFound, "not a borrow" if params[:use] == "household" && params[:direction] != "shared"

    @addition = build(addition_params)
    return render(:new, status: :unprocessable_content) unless @addition.save

    redirect_to catalog_entry_path(@entry, **card_params), status: :see_other, notice: notice_for(@addition)
  end

  private
    def set_entry
      @entry = Catalog::Entry.includes(:set, :identity).find_by!(external_key: params[:entry_external_key])
      raise ActiveRecord::RecordNotFound, "not a printing to add to a deck" unless @entry.deck_addable?

      Catalog::Entry.preload_extensions([ @entry ])
    end

    def build(fields = {})
      Deck::Addition.new(account: Current.account, entry: @entry, user: Current.user, stamp: params[:household_stamp], **fields)
    end

    # Flat fields, permitted by name: `params.expect` answers 400 when the browser omits an unchosen radio, and AC-5.1 wants a
    # 422 with a sentence; permit only `:zone_id, :quantity, :use`, never an account, user, location or kind (AC-5.3).
    def addition_params = params.permit(:zone_id, :quantity, :use).to_h.symbolize_keys

    # The sentence after a success: a proxy as spec 068 words its notice, a borrow as spec 142 AC-1.3 does, a move in copies
    # (decision 10).
    def notice_for(addition)
      if addition.use == "household"
        "Borrowed #{helpers.number_with_delimiter(addition.count)} × #{@entry.name} (#{helpers.set_number(@entry)}) for #{addition.zone.label}."
      elsif addition.proxy
        added = helpers.pluralize(helpers.number_with_delimiter(addition.count), "proxy", "proxies")
        "Added #{added} of #{helpers.proxy_name(addition.proxy)} to #{addition.zone.label}#{helpers.in_household_collection}."
      else
        copies = helpers.pluralize(helpers.number_with_delimiter(addition.count), "copy", "copies")
        "Moved #{copies} of #{@entry.name} to #{addition.zone.label}#{helpers.in_household_collection}."
      end
    end
end

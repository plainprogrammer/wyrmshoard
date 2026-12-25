# Spec 142 Story 2: "Use a household copy", the page that replaces a proxy of one's own deck by copies borrowed from the
# household collection. It is a page of the member's own collection that crosses: 404 while households don't show and in the
# household collection. The deck and proxy are found as Use my copy finds them; those reads only decide the 404, and the write
# trusts none of them, reading again inside the crossing.
# @see file:collection-and-lots.md
class Decks::Proxies::BorrowingsController < ApplicationController
  include CrossesCollections
  include FindsDeck

  before_action :refuse_the_household_collection
  before_action :set_deck
  before_action -> { set_proxy(:proxy_id) }
  before_action :require_replaceable

  # The household's free copies of the proxy's card, each with a number field.
  def new
    @borrowing = Deck::Proxy::BorrowCopies.new(proxy: @proxy, user: Current.user, stamp: nil)
  end

  # Borrows the copies chosen and lowers the proxy (one crossing), or shows the page again with the sentences (422).
  def create
    @borrowing = Deck::Proxy::BorrowCopies.new(proxy: @proxy, user: Current.user, stamp: params[:household_stamp],
      typed: submitted[:lots], shown: submitted[:shown])
    return render(:new, status: :unprocessable_content) unless @borrowing.save

    redirect_to deck_path(@deck), status: :see_other,
      notice: "Borrowed #{helpers.number_with_delimiter(@borrowing.used)} × #{@proxy.entry.name} (#{helpers.set_number(@proxy.entry)}) " \
              "for #{helpers.proxy_zone_label(@deck, @proxy.zone)}."
  end

  private
    def refuse_the_household_collection
      raise ActiveRecord::RecordNotFound, "the household collection borrows nothing" if Current.account.shared?
    end

    def require_replaceable
      raise ActiveRecord::RecordNotFound, "no vocabulary" unless Deck::Proxy.replaceable?(@proxy.entry)
    end

    # The two hashes the page posts: lot id => text. Any other parameter is never read.
    def submitted = params.permit(lots: {}, shown: {})
end

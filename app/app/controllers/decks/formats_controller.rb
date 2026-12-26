# Spec 064: the Change format page and the change. The lookup is by the deck's location id through the account, so another
# account's deck, a place and a zone are all 404 (AC-3.3, AC-3.4); the one permitted parameter is the format pair (AC-3.2).
# @see file:collection-and-lots.md
class Decks::FormatsController < ApplicationController
  before_action :set_deck

  def edit
    @change = Deck::FormatChange.new(deck: @deck, format: helpers.deck_format_selection(@deck))
    @borrowed = borrowed_copies
  end

  # A format the deck has is no change (AC-1.6); a merge past the cap re-renders the page with the alert and writes nothing
  # (AC-2.6), and so does a merge of proxies past it (spec 068 AC-6.4); an unregistered pair re-renders it with "Choose a format." on the field (AC-3.1).
  # A page that no longer tells the truth about the deck's borrowed copies, or is of another household, changes nothing and
  # reads the reload line (spec 142 AC-8.6, AC-8.7).
  def update
    @change = Deck::FormatChange.new(deck: @deck, format: params.expect(deck: [ :format ])[:format], user: Current.user,
      stamp: params[:household_stamp], shown: params[:borrowed_shown].to_s.to_i)
    if @change.save
      redirect_to decks_path, notice: helpers.format_changed_message(@deck, @change), status: :see_other
    else
      redraw
    end
  rescue Lot::CapExceeded => error
    redraw(helpers.over_cap_message("Nothing changed.", error.lot))
  rescue Deck::Proxy::CapExceeded => error
    redraw(helpers.over_proxy_cap_message("Nothing changed.", error.proxy))
  rescue Household::Crossing::Refused
    redirect_to collection_landing(request.fullpath, account: Current.account), status: :see_other, alert: DrawnForCollection::RELOAD
  end

  private
    def set_deck = @deck = Current.account.decks.includes(:location).find_by!(location_id: params[:deck_id])

    # The borrowed copies the page is drawn with (spec 142 AC-8.7); a person alone pays no statement.
    def borrowed_copies = Current.households_show? ? @deck.borrowed_copies : 0

    def redraw(alert = nil)
      flash.now[:alert] = alert if alert
      @borrowed = borrowed_copies
      render :edit, status: :unprocessable_content
    end
end

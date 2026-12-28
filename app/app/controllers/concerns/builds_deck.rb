# What the controllers of a deck's build mode share (spec 173): finding the deck through the signed-in account, reading
# what the build page draws, and the two ways a write is answered, a redirect back to the page or the page again with the
# refusal above it. A form carries the zone that was on screen as `view`, so both come back to it.
# @see file:collection-and-lots.md
module BuildsDeck
  extend ActiveSupport::Concern
  include FindsDeck

  private
    # The row a card's route names, after `set_deck`: the deck's zone by its key and the printing by its catalog id. An
    # unknown one is a 404; a known printing with no row there is a changed row (spec 173 AC-5.3), which the action says.
    def set_card
      @zone = @deck.zone(params[:zone])
      raise ActiveRecord::RecordNotFound, "not a printing id" unless params[:entry_id].to_s.match?(Location::ID_TEXT)

      @entry = Catalog::Entry.includes(:set).find(params[:entry_id])
    end

    # What a row's action is made of: the row, and what the page showed of it.
    def card_action
      { account: Current.account, user: Current.user, deck: @deck, zone: @zone, entry: @entry,
        shown: params.expect(shown: %i[owned borrowed proxy cuts]) }
    end

    # Takes a row's action or an Undo and answers it: back to the page at what was acted on, or the page with why nothing changed.
    #
    # @param action [Deck::Build::Action, Deck::Build::Undo]
    def act(action)
      action.call!
      redirect_to_build(anchor: action.anchor)
    rescue Deck::Build::Action::Refused => refusal
      render_build(alert: refusal.message, status: :unprocessable_content)
    end

    # The zone key the request says is on screen, nil for none. A write carries it as `view`; on a card's route `zone` is
    # the card's own.
    def view_key = params[:view].to_s.presence

    # What the build page draws: `@build`, the member's `@sitting` (nil before their first change; reading makes none),
    # the collectible's `@shape` (nil for none) and `@on_screen`, the zone shown under its tab.
    def load_build
      @build = Deck::Build.new(@deck, account: Current.account)
      @sitting = Deck::BuildSitting.of(account: Current.account, user: Current.user, deck: @deck)
      @shape = Catalog::DeckShape.answer(@deck.collectible_type, @build.zones)
      @on_screen = @build.zone_on_screen(view_key)
    end

    # The build page, read now, so after a refused write it shows the rows as they are.
    #
    # @param alert [String, nil] why nothing was changed
    # @param status [Symbol]
    def render_build(alert: nil, status: :ok)
      load_build
      flash.now[:alert] = alert if alert
      render "decks/builds/show", status:
    end

    # Back to the build page on the zone the form was sent from, at 303.
    #
    # @param anchor [String, nil] the id of the row or zone acted in, which a page without scripting opens at
    def redirect_to_build(anchor: nil) = redirect_to(deck_build_path(@deck, zone: view_key, anchor:), status: :see_other)
end

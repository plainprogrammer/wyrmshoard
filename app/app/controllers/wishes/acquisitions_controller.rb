# Got it (spec 117 decisions 1 to 7): the chooser of a wish for any printing, the form, and the write (`Wish::GotIt`). The
# wish is found through `Current.account`, so another account's is a 404; nothing in a request names an account or a card.
# The printing travels in the address as `printing=<external_key>`, never in a field.
#
# The chooser's `set` and `page` and the list's `return_to` are carried to every page and answer, so the collector comes back
# to where they were.
#
# @see file:collection-and-lots.md
class Wishes::AcquisitionsController < ApplicationController
  before_action :set_wish, :require_vocabulary, :set_back_path

  # The location chosen in the form was removed after it was found: the foreign key refused the write (spec 117 AC-4.5).
  rescue_from(ActiveRecord::InvalidForeignKey) { raise ActiveRecord::RecordNotFound }

  # The form for the wish's printing or the one the address names; else the chooser.
  def new
    @entry = @wish.entry || named_printing
    return render_chooser unless @entry

    @form = Wish::GotIt::Form.for(wish: @wish, entry: @entry)
    render_form
  end

  # Does the Got it and goes back to the list with its message, or answers as spec 117 decisions 5 and 6 refuse it.
  def create
    write = Wish::GotIt.new(session: Current.session, wish: @wish, printing_key:, fields: lot_params, shown: shown_params,
      location: chosen_location)

    case write.save
    when :done then done(write)
    when :no_printing then redirect_to chooser_path, status: :see_other
    when :changed then write.form ? refuse(write) : redirect_to(chooser_path, status: :see_other, alert: Wish::GotIt::CHANGED)
    when :invalid then refuse(write)
    end
  rescue Household::EntryLimit::Reached => error
    # The write rolled back, the wish and an earlier Got it's record with it; its form and what it saw are still here.
    write.form.errors.add(:quantity, helpers.entry_limit_refusal(error))
    refuse(write)
  end

  private
    def set_wish = @wish = Current.account.wishes.includes(:identity, entry: %i[set identity]).find(params[:wish_id])

    # Finishes and conditions are the collectible's words, so one this instance no longer registers can't be got.
    def require_vocabulary
      raise ActiveRecord::RecordNotFound, "no vocabulary" unless Catalog.collecting.key?(@wish.identity.collectible_type)
    end

    # `@carried` is what goes on to every page and answer. Read as text here, once, so a nested parameter in a hand-made
    # address reads as nothing useful instead of reaching a URL helper, which refuses it.
    def set_back_path
      @back_path = safe_return_to(wishes_path)
      @carried = { set: params[:set].to_s.presence, page: params[:page].to_s.presence, return_to: @back_path }
    end

    def printing_key = params[:printing].to_s.presence

    # The choice the address names, for a wish for any printing: nil with none named, a 404 for one the chooser wouldn't list.
    def named_printing
      return unless printing_key

      Wish::PrintingChoices.new(wish: @wish).find(printing_key) || raise(ActiveRecord::RecordNotFound, "not one of the wish's printings")
    end

    def chooser_path = new_wish_acquisition_path(@wish, **@carried)

    def render_chooser
      @choices = Wish::PrintingChoices.new(wish: @wish, set_code: params[:set].to_s, page: params[:page].to_s)
      render :choose
    end

    # Every form sends back the wish as it was read for this answer (spec 117 decision 6): after a send, as the write read it
    # under its lock, so an edit made after a refused write rolled back counts as a change on the next send.
    def render_form(status: :ok, shown: Wish::GotIt.shown_for(@wish))
      @shown = shown
      @choices = Location::Choices.new(Current.account)
      render :new, status:
    end

    def refuse(write)
      @entry, @form = write.entry, write.form
      render_form(status: :unprocessable_content, shown: write.seen)
    end

    # `flash[:got_it]` is apart from a bulk removal's `flash[:undo]`, so each message posts to its own Undo.
    def done(write)
      flash[:got_it] = write.acquisition.id
      redirect_to @back_path, status: :see_other, notice: done_notice(write)
    end

    def done_notice(write)
      entry = write.entry
      added = "Added #{write.added.to_fs(:delimited)} × #{entry.display_name} (#{helpers.set_number(entry)})"
      "#{added} to #{helpers.added_to(write.location)}, and #{still_wanted(write.remaining)}."
    end

    def still_wanted(remaining)
      return "the wish is done" if remaining.zero?

      "#{helpers.by_collection("you still want", "the household still wants")} #{remaining.to_fs(:delimited)}"
    end

    # A deck's own row, another account's location, a missing one and text that isn't an id are 404 (spec 117 AC-4.4).
    def chosen_location
      id = lot_params[:location_id].presence
      Current.account.locations.find_placeable!(id) if id
    end

    def lot_params = params.expect(lot: %i[quantity finish condition price_paid location_id])

    # What the form showed; nil, which counts as changed, when it sent none.
    def shown_params = params.permit(shown: %i[quantity printing finish])[:shown]
end

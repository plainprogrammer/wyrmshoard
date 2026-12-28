class LotsController < ApplicationController
  before_action :set_entry, only: %i[new create]
  before_action :set_lot, only: %i[edit update destroy]
  before_action :set_choices, only: %i[new create edit update]

  # The location chosen in the form was removed after it was found: the foreign key refused the write (spec 032 AC-6.7).
  rescue_from(ActiveRecord::InvalidForeignKey) { raise ActiveRecord::RecordNotFound }

  def new
    @form = Lot::Form.new(entry: @entry)
  end

  def create
    location = chosen_location
    @form = Lot::Form.new(**lot_params.to_h.symbolize_keys, entry: @entry)
    return render(:new, status: :unprocessable_content) unless @form.valid?

    attributes = @form.lot_attributes
    Lot.add!(account: Current.account, entry: @entry, location:, **attributes)
    redirect_to catalog_entry_path(@entry, **card_params), status: :see_other,
      notice: "Added #{attributes[:quantity]} × #{@entry.name} (#{helpers.set_number(@entry)}) to #{helpers.added_to(location)}."
  rescue ActiveRecord::RecordInvalid => error
    @form.absorb(error.record)
    render :new, status: :unprocessable_content
  rescue Household::EntryLimit::Reached => error
    @form.errors.add(:quantity, helpers.entry_limit_refusal(error))
    render :new, status: :unprocessable_content
  end

  def edit
    @form = Lot::Form.from(@lot)
  end

  def update
    # A location not sent keeps the place the write finds the lot in; blank is "No location" (spec 032 O3).
    place = lot_params.key?(:location_id) ? { location: chosen_location } : {}
    @form = Lot::Form.new(**{ location_id: @lot.location_id&.to_s }.merge(lot_params.to_h.symbolize_keys), entry: @lot.entry)
    return render(:edit, status: :unprocessable_content) unless @form.valid?

    @lot.revise!(@form.lot_attributes.merge(place), shown_quantity: params[:shown_quantity], shown_location: params[:shown_location])
    redirect_to lot_return_path(@lot.entry), status: :see_other, notice: "Saved#{helpers.in_household_collection}."
  rescue ActiveRecord::RecordInvalid
    if @lot.errors.of_kind?(:quantity, :stale)
      # The page is redrawn with what the lot holds now, and the next send is judged against that (spec 139 AC-6.1).
      @form.quantity = @lot.quantity.to_s
      @shown_quantity = @lot.quantity
    end
    if @lot.errors.of_kind?(:location, :stale)
      # Likewise the place: the field goes to where the lot is now, so the next send moves nothing back (spec 139 AC-6.5).
      @form.location_id = @shown_location = @lot.location_id.to_s
      @form.errors.add(:location_id, Lot::MOVED)
    end
    @form.absorb(@lot)
    render :edit, status: :unprocessable_content
  end

  def destroy
    entry = @lot.entry # read before the removal, which reads the lot again and forgets what was loaded with it
    removed = @lot.remove!
    BulkRemoval.supersede!(Current.session)
    redirect_to lot_return_path(entry), status: :see_other,
      notice: "Removed #{removed} × #{entry.name} (#{helpers.set_number(entry)}) from #{helpers.collection_words}."
  end

  private
    def set_entry = @entry = Catalog::Entry.includes(:set).find_by!(external_key: params[:entry_external_key])

    # The lot's place and its deck are joined into the lot's own statement (not preloaded): a separate lookup of the lot's place
    # would come before the lookup of the place the form names, and the race of spec 032 AC-6.7 needs that order the other way.
    # A borrowed lot is closed: only a return changes it, so it is not found here (spec 142 AC-4.3).
    def set_lot = @lot = Current.account.lots.not_borrowed.eager_load(location: :parent).includes(entry: :set).find(params[:id])

    # What the form's Location select offers: the account's places and the zones of its decks (spec 065 decision 2).
    def set_choices = @choices = Location::Choices.new(Current.account)

    # The place or zone the form names, nil for none; a deck's own row, another account's location, a missing one and text that
    # isn't an id are 404 (spec 065 AC-1.7). Its parent is loaded so the notice can read "Deck › Zone".
    def chosen_location
      id = lot_params[:location_id].presence
      Current.account.locations.find_placeable!(id) if id
    end

    def lot_params = params.expect(lot: %i[quantity finish condition price_paid location_id])
end

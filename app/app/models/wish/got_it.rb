# Turns a wish, or part of it, into owned copies in one write (spec 117 decision 7): the copies are added as any add is, the
# wish is lowered or removed, and the session's Got it record is made. All of it happens or none does. One instance is one
# attempt: call {#save} once, then read what it did.
#
# @see file:collection-and-lots.md
class Wish::GotIt
  # Sentence of a wish that differs from the one the form showed (spec 117 decision 6).
  CHANGED = "This wish changed. Check it and try again."

  # The wish as a form sends it back, so that {#save} can tell whether it has changed since (spec 117 decision 6). Loads the
  # wish's printing when it names one.
  #
  # @param wish [Wish]
  # @return [Hash{String => String}] "quantity", "printing" (external key or ""), "finish" (key or "")
  def self.shown_for(wish)
    { "quantity" => wish.quantity.to_s, "printing" => wish.entry&.external_key.to_s, "finish" => wish.finish.to_s }
  end

  # @return [Catalog::Entry, nil] the printing judged: the wish's own, else the choice the address names; nil when none
  attr_reader :entry
  # @return [Wish::GotIt::Form, nil] the fields and their errors; nil without a printing
  attr_reader :form
  # @return [Wish::Acquisition, nil] the record of a write that was done
  attr_reader :acquisition
  # @return [Integer, nil] the copies added by a write that was done
  attr_reader :added
  # @return [Integer, nil] how many more the wish wants after a write that was done, 0 when it went
  attr_reader :remaining
  # @return [Location, nil] the location the copies go into
  attr_reader :location
  # @return [Hash{String => String}, nil] {.shown_for} of the wish as {#save} read it under its lock
  attr_reader :seen

  # @param session [Session] whose Undo it will be
  # @param wish [Wish] found through the signed-in account, with no unsaved changes
  # @param printing_key [String, nil] the printing named in the address, read for an any-printing wish only
  # @param fields [Hash{Symbol => String}] quantity, finish, condition, price_paid, location_id; permitted request
  #   parameters too
  # @param shown [Hash{String => String}] what the form showed; anything else counts as changed
  # @param location [Location, nil] resolved by the caller through the account
  def initialize(session:, wish:, printing_key:, fields:, shown:, location:)
    @session = session
    @wish = wish
    @printing_key = printing_key
    @fields = fields.to_h.symbolize_keys
    @shown = shown.try(:stringify_keys)&.to_h
    @location = location
  end

  # Adds the copies and lowers the wish, or says why not. One transaction, a savepoint inside a caller's: the wish is read
  # again under the write lock before anything is judged or written, and any answer but `:done` writes nothing. Whether the
  # wish changed is judged first, before the printing named and the fields. Takes the account from the wish.
  #
  # @return [Symbol] `:done`; `:changed`, with a {#form} for the wish as it is now when there is a printing; `:invalid`, with
  #   the errors on {#form}; or `:no_printing`, an any-printing wish with no printing named
  # @raise [ActiveRecord::RecordNotFound] when the wish has been removed, or the address names a printing that isn't a choice
  # @raise [ActiveRecord::InvalidForeignKey] when the location has been removed since it was found
  # @raise [Household::EntryLimit::Reached] when the printing is new to a household at its plan's ceiling; the whole
  #   transaction rolls back
  def save
    Wish.transaction(requires_new: true) do
      @wish.lock!
      @entry = @wish.entry || Wish::PrintingChoices.new(wish: @wish).find(@printing_key)
      @seen = self.class.shown_for(@wish)
      next changed unless @shown == @seen
      next no_printing unless @entry

      # A send with no quantity field is refused as a blank one is (spec 117 decision 5): only the form a GET opens, and
      # the one drawn for a changed wish, start at the wish's quantity, so nothing is added that the collector didn't say.
      @form = Form.for(wish: @wish, entry: @entry, quantity: nil, **@fields)
      @form.valid? ? write : :invalid
    end
  rescue ActiveRecord::RecordInvalid => error
    @form.absorb(error.record)
    @wish.reload
    :invalid
  end

  private
    # The wish is not what the form showed. With a printing the form is drawn again for the wish as it is now: its quantity,
    # what was typed for the rest, a finish only while the printing offers it, and the one sentence.
    def changed
      if @entry
        @form = Form.for(wish: @wish, entry: @entry, **@fields.except(:quantity))
        @form.finish = nil unless @form.vocabulary.finishes_for(@entry).include?(@form.finish)
        @form.errors.add(:quantity, CHANGED)
      end
      :changed
    end

    def no_printing
      raise ActiveRecord::RecordNotFound, "not one of the wish's printings" if @printing_key.present?

      :no_printing
    end

    # In this order: the earlier record is spent before the new one is made, since a session has one usable record, and the
    # wish is kept as it was before it is lowered.
    def write
      account = @wish.account
      attributes = @form.lot_attributes
      Wish::Acquisition.supersede!(@session)
      lot = Lot.add!(account:, entry: @entry, location:, **attributes)
      wish_data = Wish::Acquisition.snapshot(@wish)
      left = @wish.quantity - attributes[:quantity]
      left.zero? ? @wish.destroy! : @wish.update!(quantity: left)
      @acquisition = Wish::Acquisition.create!(session: @session, account:, lot:, wish: (@wish unless @wish.destroyed?),
        quantity: attributes[:quantity], wish_data:)
      @added, @remaining = attributes[:quantity], left
      :done
    end
end

# "Return to the household…" (spec 142 Story 5): the borrowed copies of one printing in one zone of the member's own deck, as
# the page lists them, and their return. The write is a crossing (`Household::Crossing`): it reads the membership and both
# accounts inside itself, finds the deck and zone through the member's own one and the lots through their linked loans
# (`Loan.linked`), judges what was typed against them and returns them ({Loan::Returning}), or changes neither collection.
#
# What the form posts: `lots[<lot id>]`, the number typed, blank is 0, and `shown[<lot id>]`, the lot's quantity as the page
# drew it. A positive number for a lot that isn't borrowed there is a 404, as a lot id of another collection is (spec 142
# AC-8.1). A positive number for a lot that no longer holds the shown quantity returns nothing from any lot, so that one form
# sent twice returns once (spec 154); a lot with nothing shown is not judged on it. Collectible-agnostic.
# @see file:collection-and-lots.md
class Deck::Return
  # One borrowed lot as the page draws it: the lot, the household place it goes back to (nil for none), what was typed for it
  # (all of it before anything was) and its sentences.
  Row = Data.define(:lot, :from, :typed, :errors)

  # @return [Array<String>] the sentences for the lots' fieldset
  attr_reader :fieldset_errors
  # @return [Integer, nil] the copies returned by a successful {#save}
  attr_reader :count

  # A return not yet made; {#save} makes it. Reads and writes nothing.
  #
  # @param user [User] the signed-in member
  # @param stamp [String, nil] the page's `household_stamp`; only {#save} judges it
  # @param deck_id [String, Integer] the location id of a deck of the member's own collection
  # @param zone [String] the zone's key
  # @param entry_key [String, nil] the printing's external key
  # @param typed [Hash, nil] `lots` as posted: lot id => text
  # @param shown [Hash, nil] `shown` as posted: lot id => the quantity the page showed, as text
  def initialize(user:, stamp:, deck_id:, zone:, entry_key:, typed: {}, shown: {})
    @user, @stamp, @deck_id, @zone_key, @entry_key = user, stamp, deck_id.to_s, zone.to_s, entry_key.to_s
    @typed = typed.to_h.transform_keys(&:to_s)
    @shown = shown.to_h.transform_keys(&:to_s)
    reset
  end

  # The deck, read with the lots.
  #
  # @return [Deck]
  # @raise [ActiveRecord::RecordNotFound] as {#rows}
  def deck = lots && @deck

  # The zone's location, read with the lots.
  #
  # @return [Location]
  # @raise [ActiveRecord::RecordNotFound] as {#rows}
  def zone = lots && @zone

  # The borrowed lots as {Row}s, by finish, condition and price paid. Empty when nothing of that printing is borrowed for the
  # zone. Read once, until {#save} reads them again inside its write.
  #
  # @return [Array<Row>]
  # @raise [ActiveRecord::RecordNotFound] for a deck or a zone that isn't one of the member's own, or a member with no
  #   household collection
  def rows
    lots.map do |lot|
      typed = @typed.fetch(lot.id.to_s) { @typed.empty? ? lot.quantity.to_s : "0" }
      Row.new(lot:, from: @places[lot.location_id], typed:, errors: @field_errors[lot.id].dup)
    end
  end

  # Returns the copies typed, or says why not.
  #
  # @return [Boolean] false, with sentences on {#fieldset_errors} and the rows, when nothing was written
  # @raise [ActiveRecord::RecordNotFound] when no borrowed lot is left there, or a positive number names another lot
  # @raise [Household::Crossing::Refused] with nothing written
  def save
    reset
    Household::Crossing.write(user: @user, to: "shared", stamp: @stamp) do |own, household|
      read(own, household)
      raise ActiveRecord::RecordNotFound, "nothing borrowed there" if @lots.empty?

      picks = judge
      next false if invalid?

      @count = Loan::Returning.new(household:, picks:).call!
      true
    end
  rescue Lot::MoveIntoZone::Refused => refused # outside the crossing, which has rolled back
    absorb(refused)
    false
  end

  private
    def reset
      @fieldset_errors, @field_errors, @count = [], Hash.new { |errors, id| errors[id] = [] }, nil
    end

    def lots
      @lots || read(@user.account, @user.household_collection)
    end

    def read(own, household)
      raise ActiveRecord::RecordNotFound, "not a deck id" unless @deck_id.match?(Location::ID_TEXT)
      raise ActiveRecord::RecordNotFound, "no household collection" unless household

      @deck = own.decks.includes(:location).find_by!(location_id: @deck_id)
      @zone = @deck.zone(@zone_key)
      @places = Loan.linked(owner: own, zones: [ @zone.id ]).includes(:from_location).to_h { [ it.location_id, it.from_location ] }
      @lots = household.lots.where(location_id: @places.keys).joins(:entry)
        .where(catalog_entries: { collectible_type: @deck.collectible_type, external_key: @entry_key })
        .includes(:location, entry: :set).order(:finish, :condition, :price_paid_cents, :id).to_a
    end

    def invalid? = @fieldset_errors.any? || @field_errors.values.any?(&:any?)

    # Parses what was typed and checks each number against its lot, the lot against what was shown and the numbers' sum
    # against 1. Returns the `[lot, count]` pairs to return; the sentences are on the form.
    def judge
      by_id = @lots.index_by { it.id.to_s }
      picks = []
      @typed.each do |key, text|
        next unless key.match?(Location::ID_TEXT)

        count = parse(text)
        lot = by_id[key]
        if lot.nil?
          raise ActiveRecord::RecordNotFound, "not a borrowed lot there" unless count == 0
          next
        end
        changed if count&.positive? && lot.shows_other_quantity?(@shown[key])
        if count.nil? || count > lot.quantity
          @field_errors[lot.id] << choose(lot.quantity)
        elsif count.positive?
          picks << [ lot, count ]
        end
      end
      @fieldset_errors << choose(@lots.sum(&:quantity)) if !invalid? && picks.empty?
      picks
    end

    # A whole number from 0 up as typed, blank as 0, anything else nil.
    def parse(text)
      text = text.to_s.strip
      return 0 if text.empty?

      Integer(text, 10, exception: false)&.then { it if it >= 0 }
    end

    def choose(most) = format(Lot::Move::CHOOSE, most)

    # Said once, however many lots changed.
    def changed = @fieldset_errors |= [ Lot::StaleSend::SEVERAL_CHANGED ]

    # `Loan::Returning`'s reasons as this page says them: the cap, the one reason left once the picks are judged under the lock.
    def absorb(refused)
      quantities = @lots.to_h { [ it.id, it.quantity ] }
      refused.reasons.each do |id, reason|
        @field_errors[id] << (reason == :cap ? Lot::FULL_MESSAGE : choose(quantities.fetch(id)))
      end
    end
end

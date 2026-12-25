# Moves a whole deck, its zones, their copies and their proxies, between a member's own collection and their household's
# (spec 141), inside {Household::Crossing.write}. The destination's rows are new and the source's are deleted in the same
# write (spec 141 decision 8), so nothing that held an id of the deck can write across the two afterwards.
# Collectible-agnostic.
#
# @see file:collection-and-lots.md
class Deck::Crossing
  # Rows written or deleted by one statement, so that a move's statements don't grow one per lot or proxy. Half of
  # {Lot::BulkMove}'s batch of ids, since an insert here carries whole rows; neither figure is measured.
  BATCH = 500

  # The deck can't go: it borrows, or the destination has its name or is full. Nothing was written.
  class Blocked < StandardError
    # @return [Symbol] `:borrows`, `:name_taken` or `:full`
    attr_reader :reason
    # @return [String] the deck's name, and its location id in the source, for the refusal page
    attr_reader :name, :deck_id

    # @param reason [Symbol]
    # @param name [String]
    # @param deck_id [String]
    def initialize(reason, name, deck_id)
      @reason, @name, @deck_id = reason, name, deck_id
      super("the deck can't move: #{reason}")
    end
  end

  # @return [String, nil] the moved deck's name, nil until {#call!} has succeeded
  attr_reader :name

  # A move not yet made. Reads and writes nothing.
  #
  # @param user [User] the signed-in member
  # @param to [String] the destination's kind, `"personal"` or `"shared"`
  # @param stamp [String, nil] what {Household::Crossing.stamp} gave the page
  # @param deck_id [String, Integer] the deck's location id in the source
  def initialize(user:, to:, stamp:, deck_id:)
    @user, @to, @stamp, @deck_id = user, to, stamp, deck_id.to_s
  end

  # Moves the deck. It reads every row itself inside the write. Call it once; it joins a caller's transaction under
  # {Household::Crossing}'s rule.
  #
  # @return [self]
  # @raise [ActiveRecord::RecordNotFound] when the id is no deck of the source
  # @raise [Deck::Crossing::Blocked] when the deck holds borrowed copies (spec 142), or the destination has the name or is
  #   full
  # @raise [Household::Crossing::Refused] when the user may not make this crossing
  def call!
    @name = Household::Crossing.write(user: @user, to: @to, stamp: @stamp) { |source, destination| move(source, destination) }
    self
  end

  private
    # The moved deck's name.
    def move(source, destination)
      deck = find_in(source)
      refuse_while_it_borrows(deck, source)
      refuse_unless_it_fits(deck.location, destination)
      lots = remake(deck, source, destination)
      remove(deck, lots, source)
      deck.name
    end

    # Text is checked before it is compared: the database would read "12abc" as 12.
    def find_in(source)
      raise ActiveRecord::RecordNotFound, "not a deck id" unless @deck_id.match?(Location::ID_TEXT)

      source.decks.includes(:location).find_by!(location_id: @deck_id)
    end

    # A move deletes these zones and makes new ones in the other collection, which would cut the loans from them (spec 142,
    # spec 141 "What spec 142 adds"). Only an own collection's deck borrows.
    def refuse_while_it_borrows(deck, source)
      return unless Loan.linked(owner: source, zones: deck.zones).exists?

      raise Blocked.new(:borrows, deck.location.name, @deck_id)
    end

    # The name, then the limit (spec 141 decision 2). Zones are outside both.
    def refuse_unless_it_fits(location, destination)
      held = destination.locations.top_level
      raise Blocked.new(:name_taken, location.name, @deck_id) if held.exists?(name_key: location.name_key)
      raise Blocked.new(:full, location.name, @deck_id) if held.count >= Location::MAX_PER_ACCOUNT
    end

    # Makes the deck again in the destination and returns the source's lots it copied. Every column but a row's own
    # identity and times crosses, so a column added later is not dropped by a move.
    #
    # The inserts skip the models' validations on purpose: nothing is judged against the catalog or the registrations, so a
    # deck no save would accept today still moves (spec 141 decision 1). The destination's name and limit rules were judged
    # above, under the same write lock.
    def remake(deck, source, destination)
      now = Time.current
      owned = { account_id: destination.id, created_at: now, updated_at: now }
      location_id = Location.insert!(crossing(deck.location, "parent_id").merge(owned), returning: %w[id]).first["id"]
      Deck.insert!(crossing(deck, "location_id").merge(owned, location_id:))
      zone_ids = remake_zones(deck.zones.to_a, owned.merge(parent_id: location_id))

      lots = source.lots.where(location_id: zone_ids.keys).order(:id).to_a
      insert(Lot, lots.map do |lot|
        zone_id = zone_ids.fetch(lot.location_id)
        crossing(lot, "location_id", "lot_key").merge(owned, location_id: zone_id,
          lot_key: Lot.key_for(lot.finish, lot.condition, lot.price_paid_cents, zone_id))
      end)
      proxies = source.deck_proxies.where(location_id: zone_ids.keys).order(:id)
      insert(Deck::Proxy, proxies.map { crossing(it, "location_id").merge(owned, location_id: zone_ids.fetch(it.location_id)) })
      lots
    end

    # Each old zone's id to its new one. Matched by name key, which is unique within a deck, and not by the order the rows
    # come back in.
    def remake_zones(zones, owned)
      return {} if zones.empty?

      rows = zones.map { crossing(it, "parent_id").merge(owned) }
      made = Location.insert_all!(rows, returning: %w[id name_key]).to_a.to_h { [ it["name_key"], it["id"] ] }
      zones.to_h { [ it.id, made.fetch(it.name_key) ] }
    end

    # What of a source row crosses: its columns but +own+, its id, its account and its times.
    def crossing(record, *own) = record.attributes.except("id", "account_id", "created_at", "updated_at", *own)

    def insert(model, rows) = rows.each_slice(BATCH) { model.insert_all!(it) }

    # The lots first: the foreign key refuses the delete of a zone that holds one. The location's delete then takes the
    # zones, the `decks` row and the proxies, and empties a scanner sitting's place.
    def remove(deck, lots, source)
      lots.map(&:id).each_slice(BATCH) { source.lots.where(id: it).delete_all } # Safe: scoped to the source, bound ids
      deck.remove!
    end
end

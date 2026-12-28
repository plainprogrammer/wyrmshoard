# "Undo" of a deck's build page (spec 173 Story 4): the last action's copies go back where they were, and its proxies come
# back, in one write. It is judged as Got it's Undo is (spec 117): each identity must still hold at least the moved number
# where the action left it, so that only the action's own numbers go back and whatever else was added there stays
# (AC-4.4). Everything is checked before anything is written, and one failure refuses the whole.
#
# Copies go back by their identity, not their rows: lot ids and added times are not restored, and no stored finish or
# condition is judged again (decision 9). No borrowed lot is read or written: the action recorded none, and it names only
# zones of the deck and places of the collection. Takes the account and the member explicitly. Collectible-agnostic.
# @see file:collection-and-lots.md
class Deck::Build::Undo
  # Also what an older page's Undo and a second send of one are told (spec 173 AC-4.7).
  NOTHING = "There's nothing to undo.".freeze
  # The copies, or a zone they would go back into, are no longer as the action left them (AC-4.3, AC-4.8).
  CHANGED = "That can't be undone: those copies have changed since. Nothing was changed.".freeze

  # Copies to move back: the lot that holds them, where they came from and how many.
  # @api private
  Copies = Data.define(:lot, :to, :count)
  # Proxies to give back: the line the action added them to (nil for proxies it removed), the zone they came from, their
  # finish and how many.
  # @api private
  Slots = Data.define(:line, :zone, :finish, :count)

  # @return [String, nil] the id of the row the action was on, once {#call!} has returned: it is back in its zone
  attr_reader :anchor

  # An Undo not yet made. Reads and writes nothing.
  #
  # @param account [Account] the working collection
  # @param user [User] the member
  # @param deck [Deck] a deck of +account+
  # @param number [String, Integer, nil] the action number the page showed, which says which action is meant
  def initialize(account:, user:, deck:, number:)
    @account, @user, @deck, @number = account, user, deck, number
  end

  # Undoes the sitting's last action, in one write, and keeps that it did: there is then nothing to undo.
  #
  # @return [Deck::BuildSitting]
  # @raise [Deck::Build::Action::Refused] with the sentence to show; nothing was written
  def call!
    Deck::BuildSitting.transaction do
      sitting = Deck::BuildSitting.of(account:, user:, deck:)
      action = latest(sitting)
      copies = action["lots"].map { copies_to_return(action, it) }
      slots = action["proxies"].map { slots_to_return(action["entry_id"], it) }
      @anchor = "build-row-#{row_zone(action)}-#{action['entry_id']}"

      copies.each { Lot::Transfer.new(account:, lot: it.lot, to: it.to, count: it.count).call! }
      slots.each { give_back(action["entry_id"], it) }
      sitting.record!({ "kind" => "undone", "sentence" => "Undone: #{action['name']} is back as it was." })
      sitting
    end
  # Rescued outside the transaction, which has rolled back by now.
  rescue Lot::CapExceeded
    raise Deck::Build::Action::Refused, Lot::FULL_MESSAGE
  end

  private
    attr_reader :account, :user, :deck

    def refuse(sentence) = raise(Deck::Build::Action::Refused, sentence)

    def latest(sitting)
      refuse(NOTHING) unless sitting&.undoable? && sitting.action_number.to_s == @number.to_s

      sitting.action
    end

    # The zone of the row the action was on: where "One more" put its copy, else where the first thing moved came from.
    def row_zone(action)
      return action["lots"].first["to"] if action["kind"] == "more"

      (action["lots"] + action["proxies"]).first["from"]
    end

    def copies_to_return(action, moved)
      key = Lot.key_for(moved["finish"], moved["condition"], moved["price_paid_cents"], moved["to"])
      lot = account.lots.includes(:location, :entry).find_by(catalog_entry_id: action["entry_id"], lot_key: key)
      refuse(CHANGED) unless lot && lot.quantity >= moved["count"]

      Copies.new(lot:, to: origin(action["kind"], moved["from"]), count: moved["count"])
    end

    # "One more" alone took its copy from outside the deck: from no location, or from a place, which reads as no location
    # once removed (spec 173 AC-4.6). Every other action took from a zone, which must still be the deck's.
    def origin(kind, from)
      return zone(from) unless kind == "more"

      from && account.locations.places.find_by(id: from)
    end

    def slots_to_return(entry_id, moved)
      line = moved["to"] && line_in(moved["to"], entry_id, moved["finish"])
      refuse(CHANGED) if moved["to"] && !(line && line.quantity >= moved["count"])

      Slots.new(line:, zone: zone(moved["from"]), finish: moved["finish"], count: moved["count"])
    end

    # Lowers the line the action added to and adds to the one it took from, or makes it again. A new line is saved without
    # validations, which would judge its finish and printing as a new proxy's (spec 068): it is the one that was there.
    # What else they check is the zone, one of the deck's, and the cap, judged here.
    def give_back(entry_id, slots)
      slots.line&.lower_by!(slots.count)
      line = line_in(slots.zone.id, entry_id, slots.finish)
      total = slots.count + line&.quantity.to_i
      refuse(Deck::Proxy::FULL_MESSAGE) if total > Deck::Proxy::MAX_QUANTITY
      return line.change_quantity!(total) if line

      Deck::Proxy.new(account:, zone: slots.zone, catalog_entry_id: entry_id, finish: slots.finish, quantity: total).save!(validate: false)
    end

    def line_in(zone_id, entry_id, finish)
      Deck::Proxy.find_by(account_id: account.id, location_id: zone_id, catalog_entry_id: entry_id, finish:)
    end

    # The deck's zone of that id; one gone, as a change of format leaves it, refuses the Undo.
    def zone(id)
      @zones ||= deck.zones.index_by(&:id)
      @zones.fetch(id) { refuse(CHANGED) }
    end
end

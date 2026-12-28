# One press of a button on a row of a deck's build page (spec 173 FR-3): the row, one printing in one zone, is read again
# inside one write, judged against what the page showed, changed, and kept as the sitting's last action. All of it or
# none: a refusal rolls back the sitting a first change would have made.
#
# A subclass implements {#perform}, which changes the row and answers the record the sitting keeps: its `kind`, the
# printing's `entry_id` and `name` (a lot is unique by printing and `lot_key`, a proxy line by zone, printing and finish,
# so the record must say which printing), the `sentence` of the last-action line and, for Undo, `lots` entries
# (`finish`, `condition`, `price_paid_cents`, `from` and `to` as location ids, nil for no location, and `count`) and
# `proxies` entries (`finish`, `from` and `to` as zone ids, `to` nil for proxies removed, and `count`). All keys are
# Strings, as JSON gives them back.
#
# Takes the account and the member explicitly; never reads `Current.account`. A borrowed copy is never written: it is the
# household's (spec 142), in a loan location, and no subclass reads a lot outside the row's zone and the collection's own
# places. Collectible-agnostic.
# @abstract
# @see file:collection-and-lots.md
class Deck::Build::Action
  # Why an action wrote nothing; the message is the sentence the page says.
  Refused = Class.new(StandardError)
  # The row is not what the page showed: a second send of one form, or a change made elsewhere (spec 173 AC-5.1). A row
  # that is gone says this too, not a missing page (FR-3).
  CHANGED = "That card changed since this page was drawn. Nothing was changed.".freeze
  # Cut and "One fewer" send copies to the place the page named, so another one since is refused (spec 173 AC-5.2).
  CUTS_CHANGED = "The cuts place changed since this page was drawn. Nothing was changed.".freeze
  # The most lots of one row a button acts on: an action is one write, which holds the database's one write lock, so a
  # larger row is moved in bulk mode (spec 173 AC-2.18). Undo returns only what an action recorded, so it needs no limit
  # of its own.
  ROW_LIMIT = 300
  # The refusal of a larger row, by whose collection it is in (spec 127 decision 6).
  TOO_MANY = "This row holds too many separate lots to change at once. Move them in bulk mode from your collection.".freeze
  HOUSEHOLD_TOO_MANY = "This row holds too many separate lots to change at once. Move them in bulk mode from the household collection.".freeze

  # The row as read inside the write: its lots in the zone and its proxy lines, both in id order, and the three counts the
  # page showed it with. The counts are taken when it is read, since a move changes the lots it holds.
  # @api private
  Row = Data.define(:lots, :lines, :owned, :borrowed, :proxy)

  # An action not yet taken. Reads and writes nothing.
  #
  # @param account [Account] the working collection
  # @param user [User] the member, whose sitting keeps the cuts place and the last action
  # @param deck [Deck] a deck of +account+, its location loaded
  # @param zone [Location] the row's zone, one of the deck's
  # @param entry [Catalog::Entry] the row's printing, its set loaded or loadable
  # @param shown [Hash] what the page showed, as Strings: `owned`, `borrowed`, `proxy` and, for Cut and "One fewer",
  #   `cuts`, the cuts place's id or ""
  def initialize(account:, user:, deck:, zone:, entry:, shown:)
    @account, @user, @deck, @zone, @entry = account, user, deck, zone, entry
    @shown = shown.to_h.stringify_keys
  end

  # Takes the action, in one write. Starts the member's sitting when this is their first change.
  #
  # @return [Deck::BuildSitting] the sitting, with this action as its last
  # @raise [Deck::Build::Action::Refused] with the sentence to show; nothing was written
  # @raise [ActiveRecord::RecordNotFound] for an action the page doesn't offer on this row; nothing was written
  def call!
    Deck::BuildSitting.transaction do
      sitting = Deck::BuildSitting.start!(account:, user: @user, deck:)
      refuse_too_many_lots
      row = read_row
      raise Refused, CHANGED unless as_shown?(row)

      @remains = remains?(row)
      sitting.record!(perform(row, sitting))
      sitting
    end
  # Rescued outside the transaction, which has rolled back by now, the lots moved before the full one among it.
  rescue Lot::CapExceeded
    raise Refused, Lot::FULL_MESSAGE
  end

  # The id of the element of the build page to open at once {#call!} has returned: the row, or its zone when the row has
  # left it.
  #
  # @return [String]
  def anchor = @remains ? "build-row-#{zone.id}-#{entry.id}" : "build-zone-#{zone.id}"

  private
    attr_reader :account, :deck, :zone, :entry

    # Changes the row. Runs inside the write, after the row was judged.
    #
    # @abstract
    # @param row [Row]
    # @param sitting [Deck::BuildSitting]
    # @return [Hash] the record of the action, as the class comment says
    def perform(row, sitting) = raise(NotImplementedError)

    # The row's controls as the build page would draw them now, read inside the write: what a subclass asks whether the
    # page offers its button (spec 173 FR-3). The row must be in the zone, which {#call!} has judged.
    def row_control
      build = Deck::Build.new(deck, account:)
      page_zone = build.zones.find { it.id == zone.id }
      build.control(page_zone, page_zone.groups.flat_map(&:rows).find { it.entry.id == entry.id })
    end

    # The controls of a row that has a stepper.
    #
    # @raise [ActiveRecord::RecordNotFound] for a row that has none
    def stepping_control
      row_control.tap { raise ActiveRecord::RecordNotFound, "the row has no stepper" unless it.steps }
    end

    # Whether the row is still in the zone after the action: Cut and a move leave the borrowed copies (spec 173 AC-2.5).
    def remains?(row) = row.borrowed.positive?

    # One count, before anything loads the row's lots.
    def refuse_too_many_lots
      return unless account.lots.where(location_id: zone.id, catalog_entry_id: entry.id).count > ROW_LIMIT

      raise Refused, account.shared? ? HOUSEHOLD_TOO_MANY : TOO_MANY
    end

    def read_row
      lots = account.lots.where(location_id: zone.id, catalog_entry_id: entry.id).includes(:location, entry: :set).order(:id).to_a
      lines = Deck::Proxy.where(account_id: account.id, location_id: zone.id, catalog_entry_id: entry.id).order(:id).to_a
      lent = Loan.deck_lots(owner: account.id, zones: [ zone.id ]).where(catalog_entry_id: entry.id).where.not(loans: { id: nil })
      Row.new(lots:, lines:, owned: lots.sum(&:quantity), borrowed: lent.sum(:quantity), proxy: lines.sum(&:quantity))
    end

    # A row of nothing but borrowed copies, or of nothing, has no button on the page, so any press of one is out of date.
    def as_shown?(row)
      (row.owned + row.proxy).positive? && @shown.values_at("owned", "borrowed", "proxy") == [ row.owned, row.borrowed, row.proxy ].map(&:to_s)
    end

    # For the actions that send copies to the cuts place.
    def refuse_another_cuts_place(sitting)
      raise Refused, CUTS_CHANGED unless @shown["cuts"].to_s == sitting.cuts_location_id.to_s
    end

    # Moves copies of one of the row's lots as they are and answers the record of it, read before the move changes the lot.
    def transfer(lot, to:, count:)
      moved = { "finish" => lot.finish, "condition" => lot.condition, "price_paid_cents" => lot.price_paid_cents,
        "from" => lot.location_id, "to" => to&.id, "count" => count }
      Lot::Transfer.new(account:, lot:, to:, count:).call!
      moved
    end

    def record(kind, sentence, lots: [], proxies: [])
      { "kind" => kind, "entry_id" => entry.id, "name" => name, "sentence" => sentence, "lots" => lots, "proxies" => proxies }
    end

    # The card without its set, as the last-action lines name it: the page is the deck.
    def name = entry.display_name

    # The card with a count of copies before it, a count of 1 left out.
    def counted(count) = count == 1 ? name : "#{delimited(count)} #{name}"

    def proxy_words(count) = "#{delimited(count)} #{count == 1 ? 'proxy' : 'proxies'}"

    # A household's deck holds no borrowed copy, so this never meets "in the household collection".
    def staying(count)
      return "" if count.zero?

      " #{delimited(count)} borrowed #{count == 1 ? 'copy stays' : 'copies stay'} until returned."
    end

    def place_words(place) = place ? place.name : "no location"

    def delimited(number) = ActiveSupport::NumberHelper.number_to_delimited(number)
end

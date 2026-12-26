# Moves every copy of a bulk selection from the member's working collection to the other one of their pair, into one place
# there or none (spec 140). It is set-based: moving lots one at a time through {Lot::Crossing} would hold the write lock
# past its timeout at a few thousand lots. All or nothing, inside {Household::Crossing.write}. Collectible-agnostic.
#
# What arrives is what {Lot::Crossing} would have left, lot for lot: the printing, finish, condition, price paid and count,
# joined to the destination's lot of that identity or in one new row. The source rows are removed, never re-pointed at
# another account, so what pointed at them loses the pointer as when a lot is removed (ADR 0038). No model is saved, so
# callbacks and validations are this class's to stand in for; the keys are {Lot.key_for}'s (ADR 0025).
#
# @example
#   Lot::BulkCrossing.new(user: Current.user, session: Current.session, to: "shared", stamp: params[:household_stamp],
#     location_id: form[:location_id], counted: params[:counted]).call!
#
# @see file:tenancy-and-accounts.md
class Lot::BulkCrossing
  # At most this many lots in one move (spec 140 decision 9, the maintainer's ruling): the crossing holds the database's
  # one write lock, and 5,000 lots stays inside spec 006's 2-second bar with room for a slower host than the one measured.
  LIMIT = 5_000
  BATCH = Lot::BulkMove::BATCH # ids or rows per statement

  # What a selection holds, as the move page shows it: its lots and copies, the {.digest} its form carries, and whether any
  # lot has a price paid or a place. Over {LIMIT} the lots are not read: +digest+ is nil, +priced+ and +placed+ false.
  Counted = Data.define(:lots, :copies, :digest, :priced, :placed)
  # What a move did: the copies that crossed, and the destination's place or zone that holds them, nil for none.
  Result = Data.define(:moved, :place)

  # More than {LIMIT} lots are selected; build it with {.too_many}. Its message is what the page says.
  class TooMany < StandardError; end

  # The selection is not the one the page counted: a lot was added or removed, or its quantity changed (decision 6). Its
  # message is what the page says.
  class Changed < StandardError
    MESSAGE = "The selection changed since this page opened. Check the count and move again.".freeze

    def initialize = super(MESSAGE)
  end

  # A selected lot's finish or condition is no longer offered, so it may not be saved where it would go (decision 7).
  class Unsaveable < StandardError
    # The first such lot in the bulk table's order, its entry and set loaded.
    attr_reader :lot

    # @param lot [Lot] with its entry and set loaded
    def initialize(lot)
      @lot = lot
      super("#{lot.entry.name} has a finish or condition that isn't offered any more")
    end
  end

  # The refusal of a selection over {LIMIT}, built here so that the page can say it on a GET as the move says it.
  #
  # @param count [Integer] the lots selected
  # @return [TooMany]
  def self.too_many(count)
    lots, limit = [ count, LIMIT ].map { ActiveSupport::NumberHelper.number_to_delimited(it) }
    TooMany.new("This selection has #{lots} lots. At most #{limit} can move at once. Filter the collection and move it in parts.")
  end

  # Counts a selection without writing, in two statements. At or under {LIMIT} the lots, the copies and the digest all come
  # from one read of the lots, so that a page never says a count its digest doesn't cover (spec 140 decision 6): no
  # transaction holds the two statements together, and another member may add a card between them.
  #
  # @param relation [ActiveRecord::Relation<Lot>] a selection's lots (`BulkSelection#lots`), or `Lot.none`
  # @return [Counted]
  def self.count(relation)
    total = relation.count
    return Counted.new(lots: total, copies: relation.sum(:quantity), digest: nil, priced: false, placed: false) if total > LIMIT

    rows = relation.pluck(:id, :quantity, :price_paid_cents, :location_id)
    Counted.new(lots: rows.size, copies: rows.sum { |row| row[1] }, digest: digest(rows),
      priced: rows.any? { |row| row[2] }, placed: rows.any? { |row| row[3] })
  end

  # The opaque text that stands for which lots a page counted and the copies of each (spec 140 decision 6). The server only
  # compares it with its own reading of the selection, so it can move nothing else.
  #
  # @api private
  # @param rows [Array<Array>] rows that start with a lot's id and quantity, in any order
  # @return [String] SHA-256 in hex of the `id:quantity` pairs in id order
  def self.digest(rows)
    Digest::SHA256.hexdigest(rows.sort_by(&:first).map { |id, quantity| "#{id}:#{quantity}" }.join(","))
  end

  # A move not yet made; {#call!} makes it. Reads and writes nothing.
  #
  # @param user [User] the signed-in member
  # @param session [Session] the session whose selection moves
  # @param to [String] the destination's kind, `"personal"` or `"shared"`
  # @param stamp [String, nil] what {Household::Crossing.stamp} gave the page
  # @param location_id [String, Integer, nil] a place or zone of the destination, nil or blank for none
  # @param counted [String] the digest of {Counted} the page was drawn with
  def initialize(user:, session:, to:, stamp:, location_id:, counted:)
    @user, @session, @to, @stamp, @location_id, @counted = user, session, to, stamp, location_id, counted
  end

  # Moves the copies in one write of both collections, or nothing. It reads the selection, the place and the destination's
  # lots inside the write, and refuses in the order of spec 140 decision 12 before it writes anything. It
  # joins a caller's transaction, under {Household::Crossing}'s rule: the caller lets an error leave it. It doesn't restart
  # the selection, which by then resolves to no lot.
  #
  # @return [Result]
  # @raise [Lot::BulkMove::NoLotsLeft] when the session has no selection in the source, or one that selects no lot
  # @raise [ActiveRecord::RecordNotFound] when the location is no place or zone of the destination
  # @raise [TooMany] when more than {LIMIT} lots are selected
  # @raise [Changed] when the selection is not what the page counted
  # @raise [Unsaveable] when a selected lot's finish or condition is no longer offered
  # @raise [Lot::CapExceeded] when a lot of the destination would pass 9,999 copies
  # @raise [ActiveRecord::RecordNotUnique] when a row to be added is already there, so that no copy is lost
  # @raise [Household::Crossing::Refused] when the user may not make this crossing
  def call!
    Household::Crossing.write(user: @user, to: @to, stamp: @stamp) { |source, destination| move(source, destination) }
  end

  private
    def move(source, destination)
      selection = BulkSelection.of(@session, source)
      selected = selection&.lots
      raise Lot::BulkMove::NoLotsLeft.new(source) unless selected&.exists?

      place = destination.locations.find_placeable!(@location_id) if @location_id.present?
      total = selected.count # before any lot is loaded: the write lock is held
      raise self.class.too_many(total) if total > LIMIT

      lots = selected.to_a
      raise Changed unless self.class.digest(lots.map { |lot| [ lot.id, lot.quantity ] }) == @counted

      unsaveable = unsaveable_among(lots)
      raise Unsaveable, first_in_table(source, selection, unsaveable) if unsaveable.any?

      groups = lots.group_by { |lot| [ lot.catalog_entry_id, Lot.key_for(lot.finish, lot.condition, lot.price_paid_cents, place&.id) ] }
      targets = targets_in(destination, place, groups.keys)
      over = over_the_cap(groups, targets)
      raise Lot::CapExceeded, first_in_table(source, selection, over) if over.any?

      now = Time.current
      # The destination first, then the source: all in one transaction, so a failure of either leaves both as they were.
      insert!(destination, place, groups.except(*targets.keys), now)
      add!(destination, targets, groups, now)
      delete!(source, lots.map(&:id))
      Result.new(moved: lots.sum(&:quantity), place:)
    end

    # The lots that {Lot}'s finish and condition validations would refuse, which the rows written here skip. Each
    # collectible type's vocabulary is asked once; a printing it lists no finishes for offers none.
    def unsaveable_among(lots)
      offered = {}
      entries = Catalog::Entry.where(id: lots.map(&:catalog_entry_id).uniq).pluck(:collectible_type, :id)
      entries.group_by(&:first).each do |type, pairs|
        vocabulary = Catalog.collecting_for(type)
        finishes = vocabulary.finishes_by_entry(pairs.map(&:last))
        pairs.each { |_, id| offered[id] = [ finishes.fetch(id, []), vocabulary.conditions ] }
      end

      lots.reject do |lot|
        finishes, conditions = offered.fetch(lot.catalog_entry_id)
        (lot.finish.nil? || finishes.include?(lot.finish)) && (lot.condition.nil? || conditions.key?(lot.condition))
      end
    end

    # The selected lots of every identity that would pass the cap where it goes, counting the destination's lot.
    def over_the_cap(groups, targets)
      groups.select { |key, group| group.sum(&:quantity) + (targets[key]&.quantity || 0) > Lot::MAX_QUANTITY }.values.flatten
    end

    # The lot a refusal names: the first of +lots+ in the bulk table's order, which is asked of the database for these ids
    # alone, as {Lot::BulkMove} does. Its entry and set are loaded.
    def first_in_table(source, selection, lots)
      selection.sort.apply(source.lots.joins(entry: :set).where(id: lots.map(&:id))).preload(entry: :set).first
    end

    # The destination's lots of the identities that are arriving. Only the entry and the place are filtered in SQL, as
    # {Lot::BulkMove} does: long id lists on lot_key were slow at 5,000 lots.
    def targets_in(destination, place, keys)
      destination.lots.where(location_id: place&.id, catalog_entry_id: keys.map(&:first).uniq)
        .index_by { |lot| [ lot.catalog_entry_id, lot.lot_key ] }.slice(*keys)
    end

    # One new row for each identity the destination lacks. `insert_all!`, with the bang: without it SQLite is told to skip a
    # row that conflicts, and the source delete would then lose its copies.
    def insert!(destination, place, groups, now)
      rows = groups.map do |(entry_id, key), group|
        like = group.first
        { account_id: destination.id, catalog_entry_id: entry_id, lot_key: key, finish: like.finish, condition: like.condition,
          price_paid_cents: like.price_paid_cents, location_id: place&.id, quantity: group.sum(&:quantity), created_at: now, updated_at: now }
      end
      rows.each_slice(BATCH) { |slice| destination.lots.insert_all!(slice) } # Safe: tenant-scoped; the place was looked up through the destination
    end

    # A lot that gains copies keeps its id and the time it was added. One statement sets a slice of them, each to its own
    # total: a statement for each lot was nearly half of the mover's processor time at {LIMIT}, all under the write lock.
    def add!(destination, targets, groups, now)
      totals = targets.map { |key, target| [ target.id, target.quantity + groups[key].sum(&:quantity) ] }
      totals.each_slice(BATCH) do |slice|
        quantity = slice.reduce(Arel::Nodes::Case.new(Lot.arel_table[:id])) { |cases, (id, total)| cases.when(id).then(total) }
        destination.lots.where(id: slice.map(&:first)).update_all(quantity:, updated_at: now) # Safe: tenant-scoped; ids and totals are integers read in this transaction, quoted by Arel
      end
    end

    # The database nulls or cascades what points at a lot (number-entry lines, scanner entries, Got it records, marks).
    def delete!(source, ids)
      ids.each_slice(BATCH) { |slice| source.lots.where(id: slice).delete_all } # Safe: tenant-scoped, bound ids
    end
end

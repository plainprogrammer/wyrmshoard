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

  # Counts a selection without writing: two statements, and a third that reads the lots only at or under {LIMIT}.
  #
  # @param relation [ActiveRecord::Relation<Lot>] a selection's lots (`BulkSelection#lots`), or `Lot.none`
  # @return [Counted]
  def self.count(relation)
    lots, copies = relation.count, relation.sum(:quantity)
    return Counted.new(lots:, copies:, digest: nil, priced: false, placed: false) if lots > LIMIT

    rows = relation.pluck(:id, :quantity, :price_paid_cents, :location_id)
    Counted.new(lots:, copies:, digest: digest(rows), priced: rows.any? { |row| row[2] }, placed: rows.any? { |row| row[3] })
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

  # Moves the copies in one write of both collections. It reads the selection, the place and the destination's lots inside
  # the write. It joins a caller's transaction, under {Household::Crossing}'s rule: the caller lets an error leave it. It
  # doesn't restart the selection, which by then resolves to no lot.
  #
  # @return [Result]
  # @raise [ActiveRecord::RecordNotFound] when the location is no place or zone of the destination
  # @raise [ActiveRecord::RecordNotUnique] when a row to be added is already there, so that no copy is lost
  # @raise [Household::Crossing::Refused] when the user may not make this crossing
  def call!
    Household::Crossing.write(user: @user, to: @to, stamp: @stamp) { |source, destination| move(source, destination) }
  end

  private
    def move(source, destination)
      place = destination.locations.find_placeable!(@location_id) if @location_id.present?
      lots = BulkSelection.of(@session, source).lots.to_a
      groups = lots.group_by { |lot| [ lot.catalog_entry_id, Lot.key_for(lot.finish, lot.condition, lot.price_paid_cents, place&.id) ] }
      targets = targets_in(destination, place, groups.keys)
      now = Time.current
      # The destination first, then the source: all in one transaction, so a failure of either leaves both as they were.
      insert!(destination, place, groups.except(*targets.keys), now)
      add!(destination, targets, groups, now)
      delete!(source, lots.map(&:id))
      Result.new(moved: lots.sum(&:quantity), place:)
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

    # One statement for each lot that gains copies; it keeps its id and the time it was added.
    def add!(destination, targets, groups, now)
      targets.each do |key, target|
        destination.lots.where(id: target.id).update_all(quantity: target.quantity + groups[key].sum(&:quantity), updated_at: now) # Safe: tenant-scoped, bound values; read in this transaction
      end
    end

    # The database nulls or cascades what points at a lot (number-entry lines, scanner entries, Got it records, marks).
    def delete!(source, ids)
      ids.each_slice(BATCH) { |slice| source.lots.where(id: slice).delete_all } # Safe: tenant-scoped, bound ids
    end
end

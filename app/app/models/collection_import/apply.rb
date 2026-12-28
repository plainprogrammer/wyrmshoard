# Applies +user+'s stored upload for +account+ (spec 028; spec 123 decision 9): reads, judges and prepares everything
# outside any transaction, then decides and writes inside one short all-or-nothing transaction. It touches +account+ only:
# its lots, locations, decks, proxies, wishes and currency (spec 038, spec 062, spec 068, spec 116), and, in a collection
# of one's own, +user+'s saved view (spec 123 decision 13). Collectible-agnostic.
class CollectionImport::Apply
  # +over_limit+ is the {Household::EntryLimit::Reached} of an `:over_limit` outcome, nil for every other (spec 174).
  Result = Data.define(:outcome, :import, :plan, :upload, :fingerprint, :over_limit) do
    def initialize(over_limit: nil, **) = super(over_limit:, **)
  end

  # @param account [Account] the collection to replace, which may have no user (the household collection)
  # @param user [User] who applies it, as `CollectionImport.new` takes; the account's own user unless given
  def initialize(account:, fingerprint:, confirmed:, user: account.user)
    @account = account
    @user = user
    @fingerprint = fingerprint.to_s
    @confirmed = confirmed
  end

  # Decision 13's order. The checks before the transaction are an optimisation that gives the same answer; the
  # transaction decides presence, expiry and the fingerprints once more and its answer is the authoritative one (FR-2).
  def call
    upload = @account.import_upload(@user)
    return result(:missing) unless upload
    return remove(upload, result(:expired, upload:)) if upload.expired?

    bytes = upload.read
    return remove(upload, result(:unreadable, upload:)) unless bytes

    import = CollectionImport.new(account: @account, user: @user, file: StringIO.new(bytes))
    return refuse(upload, import) unless import.applicable?

    decide(upload, import, rows_to_write(import), proxy_attributes(import), wish_attributes(import))
  end

  private
    def decide(upload, import, rows, proxies, wishes)
      ImportUpload.transaction do
        current = @account.import_upload(@user)
        next result(:missing) unless current&.id == upload.id
        next result(:expired, upload: current) if current.expired?

        checksum = current.checksum
        next remove(current, result(:unreadable, upload: current)) unless checksum

        plan = import.replan
        # A version 1 to 3 file is judged against the collector's decks again, on what the transaction holds (spec 062 AC-7.4d):
        # before the other checks, so a refusal is never shown as a stale preview offered again.
        next refuse(current, import) if import.refused?
        next remove(current, result(:nothing_to_change, import:, plan:)) if plan.nothing_to_change?

        # Judged again here, under the write lock: the preview's fingerprint can't see another account's adds, which change
        # the household's count and not this collection's plan (spec 174 AC-2.10).
        over_limit = import.entry_limit_refusal(plan)
        next remove(current, result(:over_limit, import:, plan:, over_limit:)) if over_limit

        now = plan.fingerprint(checksum)
        next stale(current, import, plan, now) unless @fingerprint == now && current.fingerprint == now
        next result(:unconfirmed, import:, plan:, upload: current, fingerprint: now) if plan.removes? && !@confirmed

        write!(plan, rows, proxies, wishes)
        remove(current, result(:applied, import:, plan:))
      end
    end

    # The stored plan changed: keep the upload with the fingerprint of the plan the collector is about to be shown.
    def stale(current, import, plan, now)
      current.update!(fingerprint: now)
      result(:stale, import:, plan:, upload: current, fingerprint: now)
    end

    # The file is destroyed row first; its blob is released after the commit, rescuing every failure (ImportUpload).
    def remove(upload, result)
      upload.remove!
      result
    end

    def refuse(upload, import)
      upload.remove!
      result(:refused, import:, upload:)
    end

    def result(outcome, import: nil, plan: nil, upload: nil, fingerprint: nil, over_limit: nil)
      Result.new(outcome:, import:, plan:, upload:, fingerprint:, over_limit:)
    end

    # Every attribute hash of the upsert, by row number, built before the lock (time parsing, price, lot key).
    def rows_to_write(import)
      import.rows.reject(&:problem?).to_h { |row| [ row.number, lot_attributes(row, import) ] }
    end

    # Every proxy row to write, by row number, built before the lock: the deck's comparison key and the zone's key (resolved to
    # the zone's id once the decks and zones are written), the entry's id, the finish and the quantity. Empty for a file older
    # than version 4 (spec 068 AC-7.8).
    def proxy_attributes(import)
      return {} unless import.proxies_counted?

      import.proxy_rows.reject(&:problem?).to_h do |row|
        deck_key, zone_key, _type, _source_id, finish = row.identity
        [ row.number, { deck_key:, zone_key:, catalog_entry_id: import.proxy_entry_id(row), finish:, quantity: row.quantity } ]
      end
    end

    # Every wish row to write, by row number, built before the lock: the card's id, the printing's or nil for any printing,
    # the finish, the price the collector would pay, the note and the file's two times. The quantity is the replanned plan's
    # (spec 116 decision 2). Empty for a file older than version 5.
    def wish_attributes(import)
      return {} unless import.wishes_counted?

      import.wish_rows.reject(&:problem?).to_h do |row|
        catalog_identity_id, catalog_entry_id = import.wish_target(row)
        [ row.number, { catalog_identity_id:, catalog_entry_id:, finish: row.finish, max_price_cents: row.max_price&.delete(".")&.to_i, note: row.note,
                        created_at: Time.iso8601(row.added_at), updated_at: Time.iso8601(row.changed_at) } ]
      end
    end

    def lot_attributes(row, import)
      lot = row.lot
      finish = lot["finish"].presence
      condition = lot["condition"].presence
      cents = lot["price_paid"]&.delete(".")&.to_i
      { account_id: @account.id, catalog_entry_id: import.entry_id(row), quantity: lot["quantity"], finish:, condition:,
        price_paid_cents: cents, **where(row),
        created_at: Time.iso8601(lot["added_at"]), updated_at: Time.iso8601(lot["changed_at"]) }
    end

    # Where the row's lot goes, resolved to an id once the places, decks and loans are written: the comparison key of its
    # place or zone, or, for a borrowed lot, `:loan`, the borrower's name as the file writes it and the source's key, which
    # says which loan the apply makes for it (spec 142; the identity's folded name would merge two spellings).
    def where(row)
      # By the identity, not the file's value: a version before 5 may hold anything as `location` and means no place by it
      # (spec 147 AC-1.10).
      return { location_key: row.identity.last } unless row.identity.last.is_a?(Location::Placement::Borrowed)

      location = row.lot["location"]

      { loan: [ location["borrowed_by"], row.identity.last.from ] }
    end

    # Delete the removed lots and proxies (those of a removed place, deck or zone are among them, so the foreign key never
    # fires), write the places, decks and zones in `DeckChanges`' order (every removal before any addition), read the places and
    # the zones once (at most 500 places and decks, a few zones each), then upsert the lots with their place and key and the
    # proxies with their zone. A household's borrowed lots get their loans between the two (`LoanChanges`, spec 142). One statement per BATCH_SIZE lots or proxies, never one per row (FR-4). The upsert is on the lot's identity, so a changed lot keeps its id (FR-9)
    # and a renamed location's lots stay where they are; the rows were validated by the reader, so the bulk statements skip
    # Lot's callbacks and validations on purpose (spec 028 FR-3, ruled 2026-10-20; AC-2.4 checks the rows against Lot). Then
    # the view (spec 032 research R3). The currency goes first, so any later statement's failure rolls it back with the lots
    # (spec 038 decision 7, AC-6.9). A proxy-only change clears no list that points at lots: only a lot makes those wrong (spec
    # 068 AC-7.11); it ends the build sittings, which count proxies too (spec 173 FR-4). The wishes follow the proxies (see `write_wishes!`), so a change of wishes alone ends only the lists that
    # point at wishes (spec 116 AC-3.8).
    def write!(plan, rows, proxies, wishes)
      @account.update!(currency: plan.currency_change.to) if plan.currency_change
      plan.removed_lots.map(&:id).each_slice(CollectionImport::BATCH_SIZE) { |ids| @account.lots.where(id: ids).delete_all }
      plan.proxies.removed.map(&:id).each_slice(CollectionImport::BATCH_SIZE) { |ids| @account.deck_proxies.where(id: ids).delete_all } # Safe: scoped to the account, bound ids; before the zones and decks they sit in
      CollectionImport::DeckChanges.write!(@account, plan.locations, plan.decks)
      places, zones = place_ids, zone_ids
      written = (plan.added_rows + plan.changed_rows).map { |row| rows.fetch(row.number) }
      loans = CollectionImport::LoanChanges.write!(@account, written, places)
      written.each_slice(CollectionImport::BATCH_SIZE) do |slice|
        upsert_lots!(slice.map { |attributes| placed(attributes, places, zones, loans) })
      end
      (plan.proxies.added + plan.proxies.changed).each_slice(CollectionImport::BATCH_SIZE) do |slice|
        upsert_proxies!(slice.map { |row| proxies.fetch(row.number) }, zones)
      end
      write_wishes!(plan.wishes, wishes) if plan.writes_wishes?
      # Only a written lot makes the lists that point at lots wrong (spec 029 decision 11, AC-9.17).
      if plan.writes_lots?
        CollectionImport::WorkingState.clear!(@account)
      elsif plan.writes_proxies?
        CollectionImport::WorkingState.clear_build_sittings!(@account)
      end
      @user.update!(collection_view: plan.view_change) if plan.view_change && @account.personal?
    end

    # The account's places by comparison key: a zone's key is never among them (spec 062 AC-8.4).
    def place_ids = @account.locations.places.pluck(:name_key, :id).to_h

    # The account's zones by `[deck key, zone key]`, the pair a lot's identity holds, so a zone is never mistaken for a place
    # or for another deck's zone of the same key.
    def zone_ids
      @account.locations.zones_of_decks.joins("JOIN locations parents ON parents.id = locations.parent_id")
        .pluck("parents.name_key", "locations.zone", "locations.id").to_h { |deck_key, zone, id| [ [ deck_key, zone ], id ] }
    end

    # One multi-row INSERT .. ON CONFLICT per batch, on the lot's identity, setting quantity and both times: what
    # Lot.upsert_all wrote, without its per-value type casting, which took 2.6 of the 4 seconds of a 50,000-lot apply that
    # replaces every lot (spec 032 Phase 8 measurement, maintainer's ruling 2026-10-24). The values go in through ?
    # placeholders, quoted by the connection (sanitize_sql_array), never interpolated; the rows were validated by the reader.
    LOT_WRITE_COLUMNS = %i[account_id catalog_entry_id quantity finish condition price_paid_cents location_id lot_key created_at updated_at].freeze
    LOT_ROW_MARKS = "(#{Array.new(LOT_WRITE_COLUMNS.size, "?").join(", ")})".freeze

    def upsert_lots!(attributes)
      sql = "INSERT INTO lots (#{LOT_WRITE_COLUMNS.join(", ")}) VALUES #{Array.new(attributes.size, LOT_ROW_MARKS).join(", ")} " \
        "ON CONFLICT (account_id, catalog_entry_id, lot_key) DO UPDATE SET quantity = excluded.quantity, created_at = excluded.created_at, updated_at = excluded.updated_at"
      Lot.connection.execute(Lot.sanitize_sql_array([ sql, *attributes.flat_map { |row| row.values_at(*LOT_WRITE_COLUMNS) } ]))
    end

    PROXY_WRITE_COLUMNS = %i[account_id location_id catalog_entry_id finish quantity created_at updated_at].freeze
    PROXY_ROW_MARKS = "(#{Array.new(PROXY_WRITE_COLUMNS.size, "?").join(", ")})".freeze

    # One multi-row INSERT .. ON CONFLICT per batch on the proxy's identity, setting the quantity, so a changed proxy keeps its
    # id and its `created_at`: what `Deck::Proxy.upsert_all` would write, through placeholders like the lots' (the rows were
    # validated by the reader, so the model's validations are skipped on purpose, spec 028 FR-3; a spec checks the written rows
    # against `Deck::Proxy`). The conflict target is the unique index's expression, which also holds for a NULL finish.
    def upsert_proxies!(attributes, zones)
      now = Time.current
      rows = attributes.map do |row|
        [ @account.id, zones.fetch([ row[:deck_key], row[:zone_key] ]), row[:catalog_entry_id], row[:finish], row[:quantity], now, now ]
      end
      sql = "INSERT INTO deck_proxies (#{PROXY_WRITE_COLUMNS.join(", ")}) VALUES #{Array.new(rows.size, PROXY_ROW_MARKS).join(", ")} " \
        "ON CONFLICT (location_id, catalog_entry_id, COALESCE(finish, '')) DO UPDATE SET quantity = excluded.quantity, updated_at = excluded.updated_at"
      Deck::Proxy.connection.execute(Deck::Proxy.sanitize_sql_array([ sql, *rows.flatten ]))
    end

    # End the lists that point at wishes, then delete the removed wishes, then upsert the added and changed ones, each kind by
    # itself because each has its own unique index (spec 116 FR-4). Removals go first, as for lots.
    def write_wishes!(planned, attributes)
      CollectionImport::WorkingState.clear_wish_lists!(@account)
      planned.removed.map(&:id).each_slice(CollectionImport::BATCH_SIZE) { |ids| @account.wishes.where(id: ids).delete_all } # Safe: scoped to the account, bound ids
      (planned.added + planned.changed).partition(&:printing?).zip([ PRINTING_WISH_UPSERT, ANY_PRINTING_WISH_UPSERT ]) do |rows, conflict|
        rows.each_slice(CollectionImport::BATCH_SIZE) do |slice|
          upsert_wishes!(slice.map { |row| attributes.fetch(row.number).merge(quantity: planned.quantity_to_write(row)) }, conflict)
        end
      end
    end

    WISH_WRITE_COLUMNS = %i[account_id catalog_identity_id catalog_entry_id finish quantity max_price_cents note created_at updated_at].freeze
    WISH_ROW_MARKS = "(#{Array.new(WISH_WRITE_COLUMNS.size, "?").join(", ")})".freeze
    # What a conflicting wish takes, and each kind's conflict target: the expression and the predicate of its partial unique
    # index, which also hold for a NULL finish. A printing wish takes its printing's present card too (spec 116 AC-3.10).
    WISH_UPDATE = "quantity = excluded.quantity, max_price_cents = excluded.max_price_cents, note = excluded.note, " \
      "created_at = excluded.created_at, updated_at = excluded.updated_at".freeze
    PRINTING_WISH_UPSERT = "(account_id, catalog_entry_id, COALESCE(finish, '')) WHERE catalog_entry_id IS NOT NULL " \
      "DO UPDATE SET catalog_identity_id = excluded.catalog_identity_id, #{WISH_UPDATE}".freeze
    ANY_PRINTING_WISH_UPSERT = "(account_id, catalog_identity_id, COALESCE(finish, '')) WHERE catalog_entry_id IS NULL DO UPDATE SET #{WISH_UPDATE}".freeze

    # One multi-row INSERT .. ON CONFLICT per batch on the wish's identity, so a changed wish keeps its id: the quantity is
    # set, never summed as `Wish.add!` does (spec 116 decision 2), and both times are the file's. Through placeholders like the
    # lots'; the rows were validated by the reader, so Wish's callbacks and validations are skipped on purpose (spec 028 FR-3;
    # a spec checks the written rows against `Wish`).
    def upsert_wishes!(attributes, conflict)
      rows = attributes.map { |row| row.merge(account_id: @account.id).values_at(*WISH_WRITE_COLUMNS) }
      sql = "INSERT INTO wishes (#{WISH_WRITE_COLUMNS.join(", ")}) VALUES #{Array.new(rows.size, WISH_ROW_MARKS).join(", ")} ON CONFLICT #{conflict}"
      Wish.connection.execute(Wish.sanitize_sql_array([ sql, *rows.flatten ]))
    end

    # One pass over the built attributes: the place's, zone's or loan's id and the key that carries it (`Location::Placement`).
    def placed(attributes, places, zones, loans)
      location_id = attributes[:loan] ? loans.fetch(attributes[:loan]) : Location::Placement.resolve(attributes[:location_key], places:, zones:)
      attributes.except(:location_key, :loan).merge(location_id:,
        lot_key: Lot.key_for(attributes[:finish], attributes[:condition], attributes[:price_paid_cents], location_id))
    end
end

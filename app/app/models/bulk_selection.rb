# The lots a collector has ticked in bulk mode (spec 006 FR-4), kept for their session and tied to the
# collection, filter, location and sort they were ticked under. Normally the marks are the selected lots; once "Select all"
# is ticked, every matching lot is selected and the marks are the exceptions.
class BulkSelection < ApplicationRecord
  NOTHING_SELECTED = "Select at least one item.".freeze
  NONE_LEFT = "None of the selected items are in your collection any more.".freeze
  HOUSEHOLD_NONE_LEFT = "None of the selected items are in the household collection any more.".freeze

  belongs_to :session
  belongs_to :account
  has_many :marks, class_name: "BulkSelection::Mark", dependent: :delete_all

  # The sentence for a selection whose lots are all gone, by whose collection they were in (spec 127 decision 6).
  #
  # @param account [Account, nil] nil reads as an own collection
  # @return [String]
  def self.none_left_message(account) = account&.shared? ? HOUSEHOLD_NONE_LEFT : NONE_LEFT

  # The session's selection in +account+, to write to: a session holds one, so one made in another collection is destroyed
  # first, its marks with it, and a new, empty one made (spec 123 decision 9). Writes, in a transaction, and is safe to
  # call again.
  #
  # @param session [Session]
  # @param account [Account] the collection; a request passes `Current.account`
  # @return [BulkSelection]
  def self.for(session, account = session.working_account)
    transaction do
      of(session, account) || begin
        where(session:).destroy_all
        create!(session:, account:)
      end
    end
  end

  # The session's selection in +account+, to read: nil when the session has none or its selection was made in another
  # collection, so no page shows or acts on what the session no longer works in (spec 123 AC-3.5). Writes nothing.
  #
  # @param session [Session]
  # @param account [Account] the collection; a request passes `Current.account`
  # @return [BulkSelection, nil]
  def self.of(session, account) = find_by(session:, account:)

  def sort = CollectionTable::Sort.from_key(sort_key)
  # The location is compared as its stored canonical string, never re-resolved (spec 037 decisions 5 and 7).
  def context?(query, sort, location: "") = self.query == query && sort_key == sort.key && location_filter == location

  # The selected lots, always within the account, the filter and the place (AC-8.1, AC-8.2). A removed or foreign location
  # matches no lot, so nothing is selected (spec 037 decision 7). A borrowed lot is never among them, whatever the filter
  # holds, so no bulk action reaches one (spec 142 AC-4.4).
  def lots
    matching = CollectionFilter.lots(account, query, location_filter).not_borrowed
    all_matching? ? matching.where.not(id: marks.select(:lot_id)) : matching.where(id: marks.select(:lot_id))
  end

  def copies = lots.sum(:quantity)
  def everything? = all_matching? && marks.none?

  # Selects lots that hold changed copies after Set condition, e.g. a merged lot (AC-6.5).
  def include!(lot_ids)
    all_matching? ? marks.where(lot_id: lot_ids).delete_all : mark!(lot_ids - marks.pluck(:lot_id))
  end

  # The selected lots' collectible vocabulary; a selection spans one collectible (spec 006 Non-Goals).
  def vocabulary = Catalog.collecting_for(lots.pick(Catalog::Entry.arel_table[:collectible_type]) || Catalog.collecting.keys.first)

  # Starts again under a filter, location and sort: Edit many, a changed filter or sort, a removal (FR-4, AC-7.3; spec 037
  # decision 5), a move to the other collection (spec 140 decision 10), and the shortcut on a place's or a deck's refusal
  # page (spec 059 decision 3; spec 067, through `BulkModeShortcut`). Nothing is selected unless `all:`; then every matching lot is, with no exceptions, set in the same
  # transaction so a failure can't leave the filter stored with nothing ticked.
  # The marks are this selection's own rows, so deleting them in SQL skips nothing.
  #
  # @param query [String] the name filter, already normalised
  # @param sort [CollectionTable::Sort] the table's order
  # @param location [String] the location filter's canonical string (`""`, `"none"`, an id or `deck:<id>`)
  # @param all [Boolean] select every matching lot (the header's state) instead of none
  # @return [true] the result of the update
  def restart!(query:, sort:, location: "", all: false)
    transaction do
      marks.delete_all
      update!(query:, sort_key: sort.key, location_filter: location, all_matching: all)
    end
  end

  # After a move (spec 041 decision 6): under all locations the moved lots still match, so the lots now holding the moved
  # copies are selected (a merged survivor, an excepted destination lot too, as after Set condition, AC-3.9); under a
  # location or "No location" they no longer match, so the selection restarts empty under the same filters and sort, as
  # after Remove (AC-3.13; spec 037 AC-5.6).
  def after_move!(lot_ids)
    return include!(lot_ids) if location_filter.empty?

    restart!(query: query, sort: sort, location: location_filter)
  end

  # Records one page's ticks (FR-4, spec v5.0.0). A header toggle (submitted unlike it was rendered, or
  # reported by scripting) resets the selection to every matching lot or nothing; then only the shown rows
  # whose tick differs from their rendered baseline apply. Without a toggle, the shown rows decide.
  # Shown ids outside the account's matching lots are ignored (AC-8.1).
  def record!(shown_ids:, ticked_ids:, header_rendered:, header_ticked:, baseline_ids: [], header_toggled: false)
    shown = CollectionFilter.lots(account, query, location_filter).where(id: shown_ids).pluck(:id)
    transaction do
      if header_toggled || header_ticked != header_rendered
        marks.delete_all
        update!(all_matching: header_ticked)
        changed = shown.select { |id| ticked_ids.include?(id) != baseline_ids.include?(id) }
        mark!(all_matching? ? changed - ticked_ids : changed & ticked_ids)
      else
        marks.where(lot_id: shown).delete_all
        mark!(all_matching? ? shown - ticked_ids : shown & ticked_ids)
      end
    end
  end

  private
    # A caller chose these ids before this write, so a lot can have gone since: removed, or moved to the other collection
    # with its deck (spec 141 AC-4.8). A mark for it fails on the foreign key, so only the lots still in the collection are
    # marked, read in the same write transaction as the insert.
    def mark!(lot_ids)
      return if lot_ids.empty?

      transaction do
        present = account.lots.where(id: lot_ids).ids
        marks.insert_all(present.map { |lot_id| { lot_id:, account_id: } }) if present.any?
      end
    end
end

# What applying a file would do with the collector's wish list (spec 116 FR-3, FR-4): applying replaces the list with the
# file's (decision 2), so wishes are compared by wish identity (decision 3) and quantities are never summed. A version 1 to
# 4 file says nothing about wishes (+rows+ is nil), so the held ones stay and nothing here counts. A held wish no good row
# matches is *removed*, a held wish a problem row only names included (the preview can't be applied then).
#
# Collectible-agnostic: a wish is a card or a printing by its type and source id, and a finish.
# @see file:data-portability.md
class CollectionImport::Wishes
  # A wish of the list, read as the file would write it: +identity+ is `ExportFormat::Rules.wish_identity`'s four values,
  # +max_price+ and +note+ the forms a file writes (two places; `ExportFormat::Rules.written_note`), +added_at+ and
  # +changed_at+ its times as a file writes them, to the second, +name+ the one the wish list shows (the printing's for a
  # printing wish, else the card's) and +updated_exact+ the time of the last change at full precision.
  Held = Data.define(:id, :identity, :quantity, :max_price, :note, :added_at, :changed_at, :name, :set_code, :collector_number, :language, :finish, :printing, :updated_exact) do
    # What a list shows of it, in the shape of `CollectionImport::WishRows::WishRow#described`.
    def described = { set_code:, collector_number:, language:, finish:, any_finish: finish.nil?, any_printing: !printing }
  end

  # @return [Array<CollectionImport::WishRows::WishRow>] the good rows no held wish has
  attr_reader :added
  # @return [Array<CollectionImport::WishRows::WishRow>] the good rows whose held wish has another quantity, price, note or time
  attr_reader :changed
  # @return [Array<Held>] the held wishes no good row matches, by name, any printing first, then set code, collector number
  #   as a person reads it, language and finish (spec 116 AC-2.2)
  attr_reader :removed
  # @return [Integer] the good rows equal to a held wish
  attr_reader :unchanged

  # @param held [Array<Held>] the account's wishes
  # @param rows [Array<CollectionImport::WishRows::WishRow>, nil] the file's wish rows, or nil for a version 1 to 4 file
  def initialize(held, rows)
    @counted = !rows.nil?
    @added = []
    @changed = []
    @removed = []
    @unchanged = 0
    @held = held.index_by(&:identity)
    return unless @counted

    good = rows.reject(&:problem?)
    matched, @added = good.partition { |row| @held.key?(row.identity) }
    @changed, same = matched.partition { |row| differs?(row, @held.fetch(row.identity)) }
    @unchanged = same.size
    kept = matched.to_set(&:identity)
    @removed = held.reject { |wish| kept.include?(wish.identity) }.sort_by { |wish| order(wish) }
  end

  # Whether the file says anything about wishes (version 5).
  def counted? = @counted

  # The four counts the preview shows, in wishes.
  #
  # @return [Hash{Symbol => Integer}]
  def counts = { added: added.size, changed: changed.size, unchanged:, removed: removed.size }

  # Whether applying writes and removes no wish.
  def nothing_to_change? = added.empty? && changed.empty? && removed.empty?

  # Whether applying removes a wish, which needs the collector's confirmation.
  def removes? = removed.any?

  # The held wish a changed row matches.
  #
  # @param row [CollectionImport::WishRows::WishRow]
  # @return [Held]
  def held_for(row) = @held.fetch(row.identity)

  # The quantity an added or changed row leaves its wish with: the file's, never a sum (spec 116 decision 2). The one place
  # an apply takes a wish's quantity from.
  #
  # @param row [CollectionImport::WishRows::WishRow]
  # @return [Integer]
  def quantity_to_write(row) = row.quantity.to_i

  # The first `CollectionImport::LIST_LIMIT` removed wishes, for the page.
  def listed_removed = removed.first(CollectionImport::LIST_LIMIT)

  # How many removed wishes the page doesn't list.
  def more_removed = removed.size - listed_removed.size

  # What the plan's fingerprint takes from the wishes (spec 116 Design): each added row by its number, each changed row by
  # its number and the held wish's id and last change, and each removed wish by its id and last change, the last two in the
  # order of the ids. So an edit of any wish the plan would change or remove makes the preview stale.
  #
  # @return [Array]
  def fingerprint_part
    [ added.map(&:number),
      changed.map { |row| [ row.number, held_for(row).id, held_for(row).updated_exact ] }.sort_by { |part| part[1] },
      removed.sort_by(&:id).map { |wish| [ wish.id, wish.updated_exact ] } ]
  end

  private
    def differs?(row, held)
      quantity_to_write(row) != held.quantity || [ row.max_price, row.note, row.added_at, row.changed_at ] != [ held.max_price, held.note, held.added_at, held.changed_at ]
    end

    # The id only settles two wishes a person can't tell apart, so the list is the same every time.
    def order(wish)
      number = wish.collector_number.to_s
      [ wish.name, wish.printing ? 1 : 0, wish.set_code.to_s, number.match?(/\A\d/) ? 0 : 1, number.to_i, number, wish.language.to_s, wish.finish.to_s, wish.id ]
    end
end

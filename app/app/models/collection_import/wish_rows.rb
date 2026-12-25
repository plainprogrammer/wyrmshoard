# Reads a version 5 file's wishes, one row at a time, as `CollectionImport` reads its proxies (spec 116 FR-3): a problem under
# `/wishes/N` is a problem row of that wish and never a refusal of the file; a `wishes` that is missing or isn't a list is
# refused with the header's problems. Included by `CollectionImport`, whose private helpers it shares (`registered?`,
# `problem`, `field_reason`); its constants are named in full (`CollectionImport::Problem`) because the compact module name
# leaves `CollectionImport` out of the lexical scope.
#
# The rules, each with its home: the schema's keywords and `duplicate_wish` are the format's (`ExportFormat::Rules`);
# `unknown_type`, `not_in_catalog`, `unknown_finish` and `price_too_large` are the reader's, judged for a row with no problem of
# the format. A printing wish is judged by its `entry` alone and takes the printing's present card (decision 6). A finish is
# judged against the finishes the instance knows for the type, never against the printing or the card (decision 5).
# @see file:data-portability.md
module CollectionImport::WishRows
  WISH_ROW = %r{\A/wishes/(\d+)(?:/(.+))?\z}
  DUPLICATE_WISH_OF = "Same card, printing and finish as wish %d".freeze
  DUPLICATE_WISH = "Same card, printing and finish as an earlier wish".freeze
  MAX_PRICE_TOO_LARGE = "max_price is too large to record".freeze

  # One element of the file's wishes, numbered from 1. +identity+ is the wish's identity (`ExportFormat::Rules.wish_identity`),
  # nil when it can't be read; it is not the file's `identity` object, which is `card`. Every reader takes any value the file
  # holds in the row's place.
  WishRow = Data.define(:number, :wish, :identity, :problems) do
    # Whether the row can't be applied.
    def problem? = problems.any?

    # Whether the file names a printing: a printing wish, not an any-printing one.
    def printing? = wish.is_a?(Hash) && wish["entry"].is_a?(Hash)

    # The file's entry object, or an empty one when it isn't.
    def entry = object("entry")

    # The file's `identity` object, the card, or an empty one when it isn't.
    def card = object("identity")

    # The collectible type the row is judged by, its entry's for a printing wish and its card's else, when it is text.
    def collectible_type = text(judged["collectible_type"])

    # The name the file writes for what the row is judged by, when it is text.
    def name = text(judged["name"])

    # The quantity the file gives.
    def quantity = field("quantity")

    # The finish the file gives, when it is text.
    def finish = text(field("finish"))

    # The most the collector would pay, as the file writes it, when it is text.
    def max_price = text(field("max_price"))

    # The note the file gives, when it is text.
    def note = text(field("note"))

    # When the file says the wish was added, when it is text.
    def added_at = text(field("added_at"))

    # When the file says the wish was last changed, when it is text.
    def changed_at = text(field("changed_at"))

    # What the file says the row is, for a list: `any_finish` and `any_printing` only when the file writes the finish or the
    # entry as null, so a malformed or missing one doesn't read as any. Each text is cut to
    # `ExportFormat::Rules::LONGEST_PATTERNED` characters: the list writes them with `humanize` and `presence`, whose regexps
    # have the same timeout to fit in as a schema's pattern.
    def described
      { set_code: listed(entry["set_code"]), collector_number: listed(entry["collector_number"]), language: listed(entry["language"]),
        finish: listed(field("finish")), any_finish: null?("finish"), any_printing: null?("entry") }
    end

    private
      def null?(name) = wish.is_a?(Hash) && wish.key?(name) && wish[name].nil?

      def judged = printing? ? entry : card

      def field(name) = (wish[name] if wish.is_a?(Hash))

      def object(name) = field(name).is_a?(Hash) ? field(name) : {}

      def text(value) = (value if value.is_a?(String))

      def listed(value) = text(value)&.slice(0, ExportFormat::Rules::LONGEST_PATTERNED)
  end

  private
    def read_wish_rows
      wishes = @data["wishes"]
      # A duplicate is found by its identity, so its own pointer doesn't make that identity unreadable.
      failed = @problems.reject { |problem| problem.rule == "duplicate_wish" }.to_set(&:at)
      found = Hash.new { |hash, index| hash[index] = [] }
      @problems.each { |problem| (match = WISH_ROW.match(problem.at)) && found[match[1].to_i] << problem }
      identities = wishes.each_with_index.map do |wish, index|
        ExportFormat::Rules.wish_identity(wish) if ExportFormat::Rules.wish_identity_readable?(wish, "/wishes/#{index}", failed)
      end
      first = {}
      identities.each_with_index { |identity, index| first[identity] ||= index + 1 if identity }
      candidates = wishes.each_with_index.reject { |_wish, index| found.key?(index) }
      resolved = wish_resolution_problems(candidates)
      candidates.each do |wish, index|
        next unless max_price_too_large?(wish)

        resolved[index] = resolved.fetch(index, []) + [ problem("price_too_large", "/wishes/#{index}/max_price", MAX_PRICE_TOO_LARGE) ]
      end
      wishes.each_with_index.map do |wish, index|
        problems = found.fetch(index, []).map { |item| describe_wish_problem(item, first[identities[index]]) } + resolved.fetch(index, [])
        WishRow.new(number: index + 1, wish:, identity: identities[index], problems:)
      end
    end

    def describe_wish_problem(item, earlier)
      if item.rule == "duplicate_wish"
        return CollectionImport::Problem.new(rule: item.rule, at: item.at, reason: format(DUPLICATE_WISH_OF, earlier), summary: DUPLICATE_WISH)
      end

      field = WISH_ROW.match(item.at)[2]&.tr("/", ".")
      reason = case item.rule
      when "changed_before_added" then "changed_at is earlier than added_at"
      else field ? field_reason(item.rule, field) : "This row isn't a wish"
      end
      CollectionImport::Problem.new(rule: item.rule, at: item.at, reason:, summary: reason)
    end

    # The type, then the printing or the card, and the finish. Also remembers what each good row resolved to, for applying.
    # Per type it asks the vocabulary for its finishes once and reads the printings and cards in slices of `BATCH_SIZE`, so
    # the statements don't grow with the wishes.
    def wish_resolution_problems(candidates)
      found = {}
      by_type = candidates.group_by { |wish, _index| (wish["entry"] || wish["identity"])["collectible_type"] }
      by_type.each do |type, group|
        unless registered?(type)
          group.each do |wish, index|
            found[index] = [ problem("unknown_type", "/wishes/#{index}/#{judged_field(wish)}/collectible_type", "This instance doesn't collect #{type}") ]
          end
          next
        end

        finishes = Catalog.collecting_for(type).known_finishes.to_set
        printings, cards = group.partition { |wish, _index| wish["entry"] }
        entry_ids = wish_entry_ids(type, printings.map { |wish, _index| wish["entry"]["source_id"] })
        card_ids = wish_card_ids(type, cards.map { |wish, _index| wish["identity"]["source_id"] })
        group.each do |wish, index|
          target = wish["entry"] ? entry_ids[wish["entry"]["source_id"]] : card_ids[wish["identity"]["source_id"]]
          @wish_targets[index + 1] = target
          list = wish_problems(wish, index, target, finishes)
          found[index] = list if list.any?
        end
      end
      found
    end

    def wish_problems(wish, index, target, finishes)
      list = []
      list << problem("not_in_catalog", "/wishes/#{index}/#{judged_field(wish)}/source_id", "Not in this instance's catalog") unless target
      if wish["finish"] && finishes.exclude?(wish["finish"])
        list << problem("unknown_finish", "/wishes/#{index}/finish", "#{wish["finish"]} isn't a finish this instance knows")
      end
      list
    end

    # Over what a wish records (`Wish::MAX_PRICE_CENTS`); the format states no largest price. A price written longer than that
    # one is over it, as the format allows no leading zero, and is not converted: millions of digits take about a minute.
    def max_price_too_large?(wish)
      price = wish["max_price"]
      return false unless price.is_a?(String)

      # The cents' digits and the point.
      price.length > Wish::MAX_PRICE_CENTS.to_s.length + 1 || price.delete(".").to_i > Wish::MAX_PRICE_CENTS
    end

    # The field of the file a wish is judged by (decision 6).
    def judged_field(wish) = wish["entry"] ? "entry" : "identity"

    # The type's printings with these source ids, retired or not, a card or not: each source id to its card's id and its own.
    def wish_entry_ids(type, source_ids)
      wish_lookup_slices(source_ids).flat_map do |slice|
        Catalog::Entry.where(collectible_type: type, external_key: slice).pluck(:external_key, :catalog_identity_id, :id)
      end.to_h { |key, identity_id, id| [ key, [ identity_id, id ] ] }
    end

    # The type's cards with these source ids, whether or not a printing of theirs can be searched: each source id to its
    # card's id and no printing's.
    def wish_card_ids(type, source_ids)
      wish_lookup_slices(source_ids).flat_map do |slice|
        Catalog::Identity.where(collectible_type: type, external_key: slice).pluck(:external_key, :id)
      end.to_h { |key, id| [ key, [ id, nil ] ] }
    end

    # The source ids to look up, in slices of `BATCH_SIZE`. One holding U+0000 is left out, as it matches nothing: a query of
    # that many values is run again with them quoted into the statement, where SQLite refuses U+0000.
    def wish_lookup_slices(source_ids) = source_ids.uniq.reject { |id| id.include?("\0") }.each_slice(CollectionImport::BATCH_SIZE)
end

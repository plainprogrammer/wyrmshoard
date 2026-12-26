require "json_schemer"
require "strscan"

# The export format's rules for a well-formed file, versions 1 to 5 (docs/export-format/README.md, specs 017, 029, 032, 062 and 116),
# as the app applies them when it reads a file (spec 025, ADR 0021). The v<N>.schema.json files beside this file are
# byte-identical copies of those in docs/export-format/, which the published image leaves out;
# spec/models/export_format/rules_spec.rb keeps them equal.
module ExportFormat
  module Rules
    Problem = Data.define(:rule, :at)

    FORMAT = "collector-export".freeze
    # The versions this instance reads, each against its own schema. VERSION is the newest: the one the export writes and
    # the highest a reader accepts (spec 029 decision 10).
    VERSIONS = [ 1, 2, 3, 4, 5 ].freeze
    VERSION = VERSIONS.max
    # The most places and decks together a file holds from version 4 (spec 062 decision 3), and the most places of a version 2
    # or 3 file. Keep in step with the schemas' maxItems for locations and decks (a spec checks it).
    MAX_LOCATIONS = Location::MAX_PER_ACCOUNT
    # The rules a schema can't state, and the two that apply before a schema can. too_many_locations is version 4's count of
    # places and decks together, which no maxItems of one list can state. duplicate_proxy is version 4's second proxy of one
    # identity (spec 068); duplicate_wish is version 5's second wish of one identity (spec 116).
    RULES = %w[not_utf8 not_json not_a_time changed_before_added duplicate_lot duplicate_location duplicate_proxy duplicate_wish unknown_location
               too_many_locations].freeze
    SCHEMA_DIRECTORY = Pathname(__dir__)
    # A note the format's pattern counts no text in: only the pattern's `\s`, which is ECMA-262's white space and line ends.
    # U+0085 is not among them, so it is text.
    BLANK_NOTE = /\A[\t\n\v\f\r\uFEFF\u2028\u2029\p{Zs}]*\z/
    TIME = /\A(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})Z\z/
    # The most characters of a string that a schema's pattern reads as written; a longer one with no maxLength is stood in
    # for (`bounded`). A pattern's cost grows with the string and has the regexp timeout (1 s) to fit in: 30,000,000
    # characters pass it on a slow machine. This is far under it, and far over what a card, a price or a time writes. It is
    # also the longest source id the reader looks up and the most of a value a list writes (`listed`; spec 147).
    LONGEST_PATTERNED = 1_000
    # The characters the schemas' `\S` counts as space, as `String#count` reads a set: json_schemer's reading of ECMA-262's (a
    # spec keeps them equal). U+2028 is not among them there, so it is text here.
    SPACES = "\t\n\v\f\r \u00A0\u1680\u2000-\u200A\u2029\u202F\u205F\u3000\uFEFF".freeze
    # The longest number a file is read with, in characters, its sign, point and exponent among them. No field of the format
    # needs more than a few dozen, and `JSON.parse` converts a number before any rule can read it, at a cost that grows with
    # its square where Ruby has no GMP (spec 147 AC-1.8).
    LONGEST_NUMBER = 1_000
    # The most characters of a key that no field names, and the most such keys of one object, that the schema is handed: a
    # key is written into the pointer and the reason of its problem (spec 147 AC-1.4). No schema's maxLength is under
    # LONGEST_KEY, so no string that short is ever bounded.
    LONGEST_KEY = 60
    MOST_UNKNOWN_KEYS = 10
    # The most rows, of every list together, that a file may have the schema refuse before it is refused whole (spec 147
    # AC-1.16): ten times what a list of the preview writes, and far more than a hand-edited file gets wrong. Each such row's
    # problems are held until the page is drawn.
    MOST_BAD_ROWS = 1_000
    # The most objects and arrays a file is read with (spec 147 AC-1.17): `JSON.parse` builds every one before a rule can
    # count rows. An export of a size the reader takes holds far fewer.
    MOST_CONTAINERS = 1_000_000
    # Each list of rows the schema checks one at a time: its `$defs` name and the version that brought it.
    ROW_LISTS = { "lots" => [ "lot", 1 ], "proxies" => [ "proxy", 4 ], "wishes" => [ "wish", 5 ] }.freeze
    # The keys that make a lot's location a borrowed one. A version before 5 names neither, and they are always among the
    # keys kept, so that the identity and the location rules see that such a key failed.
    BORROWED_KEYS = %w[borrowed_by from].freeze
    # What `limit_passed` reads after a number's first digit: never more than it takes to tell that the number is too long.
    NUMBER_REST = /[0-9.eE+\-]{0,#{LONGEST_NUMBER}}/
    # For each pattern of a field with no maxLength: a short string the pattern judges as it judges a long one, found
    # without running a regexp. The keys are the schemas' `pattern`s; a time is 20 characters, so no long string is one.
    STAND_INS = {
      '\S' => ->(text) { text.count(SPACES) == text.length ? " " : "x" },
      '^(0|[1-9][0-9]*)\.[0-9]{2}$' => ->(text) { price_form?(text) ? "1.00" : "x" },
      "^[A-Z]{3}$" => ->(_text) { "x" },
      "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" => ->(_text) { "x" }
    }.freeze
    JSON_TYPES = %w[array boolean integer null number object string].freeze
    # The fields under a lot that make its identity (ADR 0019, ADR 0025, ADR 0028): a deck's zone has two more under its
    # location, and a borrowed lot's two others (spec 142).
    IDENTITY_FIELDS = %w[entry entry/collectible_type entry/source_id finish condition price_paid location location/deck location/zone
                         location/borrowed_by location/from].freeze
    # The fields under a proxy that make its identity (spec 068): the deck, the zone, the entry's type and source id, the finish.
    PROXY_IDENTITY_FIELDS = %w[deck zone entry entry/collectible_type entry/source_id finish].freeze
    # The fields under a wish that make its identity (spec 116 decision 3): a printing wish is judged by its entry alone, and
    # an any-printing one (its entry is null) by its card too.
    WISH_IDENTITY_FIELDS = %w[finish entry entry/collectible_type entry/source_id].freeze
    WISH_CARD_FIELDS = %w[identity identity/collectible_type identity/source_id].freeze

    def self.schema_file(version = VERSION) = SCHEMA_DIRECTORY.join("v#{version}.schema.json")

    def self.schema(version = VERSION) = (@schemas ||= {})[version] ||= JSON.parse(schema_file(version).read)

    def self.schemer(version = VERSION) = (@schemers ||= {})[version] ||= JSONSchemer.schema(schema(version), regexp_resolver: "ecma")

    # The schema of one lot, $defs/lot, whose own $refs resolve against the whole schema of its version.
    def self.lot_schemer(version = VERSION) = (@lot_schemers ||= {})[version] ||= schemer(version).ref("#/$defs/lot")

    # The schema of one proxy, $defs/proxy (version 4), checked one at a time like a lot (spec 068 decision 18).
    def self.proxy_schemer(version = VERSION) = (@proxy_schemers ||= {})[version] ||= schemer(version).ref("#/$defs/proxy")

    # The schema of one wish, `$defs/wish` (version 5), checked one at a time like a lot (spec 116 FR-3).
    #
    # @param version [Integer] a version that defines wishes, 5 or later
    # @return [JSONSchemer::Schema] whose own `$ref`s resolve against the whole schema of the version
    def self.wish_schemer(version = VERSION) = (@wish_schemers ||= {})[version] ||= schemer(version).ref("#/$defs/wish")

    # The version whose schema judges +data+: its own when this instance reads it, else the oldest. A file with a missing,
    # unreadable or unknown version is then judged as it always was: by version 1's schema, which names the version
    # (required or const at /format_version) and has no locations to miss (plan review M1; spec 029 AC-7.4: every
    # version 1 invalid example keeps exactly its one problem).
    def self.schema_version(data)
      version = data.is_a?(Hash) ? whole_number(data["format_version"]) : nil
      VERSIONS.include?(version) ? version : VERSIONS.min
    end

    # A whole number (a zero fraction is allowed, spec 017), or nil.
    def self.whole_number(value)
      case value
      when Integer then value
      when Float then value.to_i if value.finite? && value == value.floor
      end
    end

    # The file as data, or the problem that stops it being read: [data, nil] or [nil, problem]. JSON's error message
    # quotes the file, so it is dropped (spec 025 FR-6). A number too large for a float reads as Infinity, which no
    # JSON text can mean and json_schemer's integer check can't take (FloatDomainError), so it isn't readable JSON;
    # nor is one with a number over LONGEST_NUMBER characters, which is refused before anything converts it, and one with
    # more than MOST_CONTAINERS objects and arrays is `too_many_values`, refused before anything builds them (spec 147).
    def self.parse(bytes)
      text = bytes.dup.force_encoding(Encoding::UTF_8)
      return [ nil, Problem.new("not_utf8", "") ] unless text.valid_encoding?
      passed = limit_passed(text)
      return [ nil, Problem.new(passed, "") ] if passed

      data = JSON.parse(text, allow_duplicate_key: false)
      non_finite?(data) ? [ nil, Problem.new("not_json", "") ] : [ data, nil ]
    rescue JSON::ParserError
      [ nil, Problem.new("not_json", "") ]
    end

    # The rule of the limit that +text+ passes before it is parsed, or nil: `not_json` for a number over LONGEST_NUMBER
    # characters, `too_many_values` for more than MOST_CONTAINERS objects and arrays, whichever comes first. One pass, from
    # each quote, digit or opening bracket to the next: a quote starts a string, which is skipped whole, so only what is
    # outside one is counted. No regexp reads more than one string or one bounded number, so none has the whole file to get
    # through in the regexp timeout. Text that isn't JSON may be read wrongly here, but it is refused either way.
    def self.limit_passed(text)
      scanner = StringScanner.new(text)
      containers = 0
      while scanner.skip_until(/["0-9{\[]/)
        case text.getbyte(scanner.pos - 1)
        when 34 then skip_string(scanner) # "
        when 91, 123 # [ {
          return "too_many_values" if (containers += 1) > MOST_CONTAINERS
        else
          sign = scanner.pos > 1 && text.getbyte(scanner.pos - 2) == 45 ? 1 : 0 # -
          return "not_json" if sign + 1 + scanner.skip(NUMBER_REST) > LONGEST_NUMBER
        end
      end
    end

    # Moves past the rest of a string whose opening quote has been read: past its closing quote, over each escaped character,
    # or to the end of the text when it isn't closed.
    def self.skip_string(scanner)
      while scanner.skip_until(/["\\]/)
        return if scanner.string.getbyte(scanner.pos - 1) == 34 # "

        scanner.skip(/./m) # the escaped character
      end
      scanner.terminate
    end

    # Why a file isn't well-formed: an empty list when it is.
    def self.problems(bytes)
      data, problem = parse(bytes)
      problem ? [ problem ] : problems_in(data)
    end

    # Why parsed data isn't well-formed. Schema problems carry the keyword that failed. The time rules then apply to each
    # time the schema accepted, duplicate_lot to the lots whose identity can be read (spec 025 FR-2), and from version 2
    # duplicate_location to the locations (from version 4 the decks too) whose name can be read. Lists of names over the
    # limit are cut first, for the schema and every other rule alike (spec 147 AC-1.12).
    #
    # @param data [Object] the parsed file
    # @param most_bad_rows [Integer, nil] the most rows the schema may refuse: past it the only problem is
    #   `too_many_bad_rows`, no later row is checked and no other rule is judged (spec 147 AC-1.16). Nil, as for the format's
    #   own readers of it, checks every row.
    # @return [Array<Problem>]
    def self.problems_in(data, most_bad_rows: nil)
      version = schema_version(data)
      over = data.is_a?(Hash) && names_over_limit?(data, version)
      data = cut_names(data) if over
      found = schema_problems(data, version, over, most_bad_rows) or return [ Problem.new("too_many_bad_rows", "") ]
      found + rule_problems(data, found.to_set(&:at))
    end

    # What identifies a lot (ADR 0019, ADR 0025, ADR 0028): its entry's type and source id, finish, condition, price paid and,
    # from version 3, where it is. Six values for every version; the sixth is nil for versions 1 and 2, which say nothing
    # about a place (spec 032 decision 7), and for a lot in no location; otherwise it is `Location::Placement.file_key`: a
    # place's comparison key, from version 4 the pair of a deck's comparison key and a zone key (spec 062 AC-6.12), or a
    # borrowed lot's `Location::Placement::Borrowed` (spec 142), which only version 5 has a form for.
    def self.identity(lot, version = VERSION)
      lot.fetch("entry").values_at("collectible_type", "source_id") + lot.values_at("finish", "condition", "price_paid") +
        [ place_key(lot["location"], version) ]
    end

    # The sixth identity value, or nil where the version has none or the location is none of a name and (from version 4) an
    # object. A version 4 object is a deck and a zone whatever else it holds. Never raises for a value the schema would have
    # refused: those aren't compared (identity_readable?).
    def self.place_key(location, version)
      return unless version >= 3 && (location.is_a?(String) || (version >= 4 && location.is_a?(Hash)))

      location = location.slice("deck", "zone") if version < 5 && location.is_a?(Hash)
      Location::Placement.file_key(location)
    end

    # Whether the lot at +at+ has an identity to compare: it is an object, and none of its identity fields is among
    # the +failed+ pointers (spec 025 decision 1).
    def self.identity_readable?(lot, at, failed)
      lot.is_a?(Hash) && !failed.include?(at) && IDENTITY_FIELDS.none? { |field| failed.include?("#{at}/#{field}") }
    end

    # The schema's problems, in the order a whole-file pass gives them, or nil when more than +most_bad_rows+ rows have one.
    # The lots are checked one at a time against $defs/lot, each lot's errors mapped before the next lot's (spec 025
    # decision 13: json_schemer holds a result tree for everything it validates in one call), from version 4 the proxies the
    # same way against $defs/proxy, after the lots (spec 068 decision 18), and from version 5 the wishes against $defs/wish,
    # after the proxies (spec 116). The rest of the file, locations and decks included, is checked with no lots, proxies or
    # wishes; its errors at the root (a missing key) follow those of the rows, as json_schemer reports what "properties"
    # finds before the root's own "required". A `lots`, `proxies` or `wishes` that isn't a list stays in the shell, where the
    # schema names it. Data that isn't an object is checked whole. The schema is handed nothing long (`bounded`), a row at a
    # time, so no row past the limit is copied; +over+ says the lists of names were cut.
    def self.schema_problems(data, version, over, most_bad_rows)
      return problems_from(schemer(version).validate(bounded(data, schema(version), version))) unless data.is_a?(Hash)

      lists = ROW_LISTS.filter_map { |key, (_name, since)| [ key, data[key] ] if version >= since && data[key].is_a?(Array) }.to_h
      shell = bounded(data.merge(lists.transform_values { [] }), schema(version), version)
      root, header = schemer(version).validate(shell).partition { |error| error["data_pointer"].empty? }
      rows = row_problems(lists, version, most_bad_rows) or return
      problems_from(header) + (over ? [ over_limit_problem(version) ] : []) + rows + problems_from(root)
    end

    # The problems of the rows of +lists+, or nil when more than +most_bad_rows+ of them have one.
    def self.row_problems(lists, version, most_bad_rows)
      refused = 0
      lists.each_with_object([]) do |(list, rows), found|
        name = ROW_LISTS.fetch(list).first
        schemer = public_send(:"#{name}_schemer", version)
        definition = referenced("#/$defs/#{name}", version)
        rows.each_with_index do |row, index|
          errors = schemer.validate(bounded(row, definition, version)).to_a
          next if errors.empty?
          return if most_bad_rows && (refused += 1) > most_bad_rows

          found.concat(problems_from(errors, "/#{list}/#{index}"))
        end
      end
    end

    # For the schema alone: +value+ with nothing long in it, and +value+ itself, not a copy, where nothing of it was long, so
    # that an honest file costs next to nothing more. json_schemer runs a pattern whatever maxLength said, so a
    # string over its maxLength is replaced by one just over it that every pattern accepts: it fails for its length and
    # nothing else. A string with no maxLength over LONGEST_PATTERNED gets its pattern's stand-in, which the pattern judges
    # as it would the string. A key that no field names is cut to LONGEST_KEY, and only MOST_UNKNOWN_KEYS of an object are
    # kept. The file's own values are untouched, so whatever reads them afterwards (the rules a schema can't state, the
    # reader, a list) bounds what it reads itself.
    #
    # @param value [Object] the file, a row of it, or a value in one
    # @param definition [Hash, Boolean, nil] the part of the version's schema that judges it
    # @param version [Integer]
    # @return [Object] +value+, or a copy of it with what was long replaced
    # @raise [KeyError] for a long string under a pattern that has neither a maxLength nor a stand-in
    def self.bounded(value, definition, version)
      return value if value.is_a?(String) && value.length <= LONGEST_KEY
      return value unless definition.is_a?(Hash)

      definition = referenced(definition["$ref"], version) if definition["$ref"]
      case value
      when Hash then bounded_object(value, field_definitions(definition), version)
      when Array
        items = value.map { |item| bounded(item, definition["items"], version) }
        items.each_with_index.all? { |item, index| item.equal?(value[index]) } ? value : items
      when String then short_enough(value, definition)
      else value
      end
    end

    # The definition a `$ref` of the version's schema points at, looked up once.
    def self.referenced(ref, version) = ((@referenced ||= {})[version] ||= {})[ref] ||= schema(version).dig(*ref.delete_prefix("#/").split("/"))

    # The fields a schema's object names, in its `properties` and in those of its `then` and `else`, gathered once for each
    # definition (the schemas are loaded once, so a definition is one object).
    def self.field_definitions(definition)
      (@field_definitions ||= {}.compare_by_identity)[definition] ||=
        definition.values_at("then", "else").compact.reduce(definition.fetch("properties", {})) do |fields, branch|
          fields.merge(branch.fetch("properties", {})) { |_key, one, other| one.is_a?(Hash) ? one : other }
        end
    end

    # +object+ as `bounded` hands it to the schema, +fields+ being those the schema names.
    def self.bounded_object(object, fields, version)
      return object if as_it_is?(object, fields, version)

      room = MOST_UNKNOWN_KEYS - BORROWED_KEYS.count { |key| object.key?(key) && !fields.key?(key) }
      object.each_with_object({}) do |(key, item), kept|
        if fields.key?(key)
          kept[key] = bounded(item, fields[key], version)
        elsif BORROWED_KEYS.include?(key) || (room -= 1) >= 0
          kept[cut_key(key)] = item
        end
      end
    end

    # Whether +object+ holds only fields the schema names, none with anything long in it. It allocates nothing of its own.
    def self.as_it_is?(object, fields, version)
      object.each_pair { |key, item| return false unless fields.key?(key) && bounded(item, fields[key], version).equal?(item) }
      true
    end

    # A key as the schema, and so a problem's pointer, holds it.
    def self.cut_key(key) = key.length > LONGEST_KEY ? "#{key[0, LONGEST_KEY]}…" : key

    # +text+ as `bounded` hands it to the schema.
    def self.short_enough(text, definition)
      pattern = definition["pattern"]
      longest = definition["maxLength"]
      return text.length > longest ? "x" * (longest + 1) : text if longest
      return text unless pattern && text.length > LONGEST_PATTERNED

      STAND_INS.fetch(pattern).call(text)
    end

    # Whether +text+, longer than LONGEST_PATTERNED, has the form of a price: digits with no leading zero, a point and two
    # digits. `String#count` reads it in one pass.
    def self.price_form?(text)
      text[-3] == "." && !text.start_with?("0") && [ text[0...-3], text[-2..] ].all? { |digits| digits.count("^0-9").zero? }
    end

    # The first LONGEST_PATTERNED characters of a file's string, nil for any other value: what a list writes of it, since the
    # text helpers that write it use regexps with the same timeout to fit in as a schema's pattern (spec 147 AC-1.7).
    #
    # @param value [Object] a value of the file, or of a held record
    # @return [String, nil]
    def self.listed(value) = (value[0, LONGEST_PATTERNED] if value.is_a?(String))

    # Whether the file lists more names than it may, so that only the first MAX_LOCATIONS of each list are checked and what
    # a hostile file costs doesn't grow with the lists (spec 029 review M1; the validator holds a result tree, and every
    # name would be case-folded). A version 2 or 3 file is over when its locations are; a version 4 file when its locations
    # and decks together are, places and decks sharing one set of names (spec 062 decision 3, AC-6.9).
    def self.names_over_limit?(data, version)
      return false if version < 2

      count = ->(key) { data[key].is_a?(Array) ? data[key].size : 0 }
      version >= 4 ? count.("locations") + count.("decks") > MAX_LOCATIONS : count.("locations") > MAX_LOCATIONS
    end

    # The file with each list of names cut to its first MAX_LOCATIONS items.
    def self.cut_names(data)
      %w[locations decks].select { |key| data[key].is_a?(Array) }.reduce(data) { |cut, key| cut.merge(key => data[key].first(MAX_LOCATIONS)) }
    end

    # The problem of a file over the limit: the schema's own keyword for a list of locations (versions 2 and 3), and the
    # rule too_many_locations at the decks for the places and decks together (version 4), which maxItems can't state.
    def self.over_limit_problem(version) = version >= 4 ? Problem.new("too_many_locations", "/decks") : Problem.new("maxItems", "/locations")

    # Schema errors as problems, their pointers under +at+. A missing key is a problem at the key.
    def self.problems_from(errors, at = "")
      errors.flat_map do |error|
        pointer = "#{at}#{error["data_pointer"]}"
        missing = error.dig("details", "missing_keys")
        next missing.map { |key| Problem.new("required", "#{pointer}/#{key}") } if missing

        [ Problem.new(JSON_TYPES.include?(error["type"]) ? "type" : error["type"], pointer) ]
      end
    end

    def self.rule_problems(data, failed)
      return [] unless data.is_a?(Hash)

      lots = data["lots"].is_a?(Array) ? data["lots"].each_with_index.select { |lot, _index| lot.is_a?(Hash) } : []
      version = schema_version(data)
      wishes = version >= 5 && data["wishes"].is_a?(Array) ? data["wishes"].each_with_index.select { |wish, _index| wish.is_a?(Hash) } : []
      # The rows with times, each with its pointer: the lots, and from version 5 the wishes.
      timed = lots.map { |lot, index| [ lot, "/lots/#{index}" ] } + wishes.map { |wish, index| [ wish, "/wishes/#{index}" ] }
      times = [ [ "/exported_at", data["exported_at"] ] ] + timed.flat_map { |row, at| %w[added_at changed_at].map { |name| [ "#{at}/#{name}", row[name] ] } }
      checked = times.reject { |at, _value| failed.include?(at) }
      real = checked.select { |_at, value| moment?(value) }.to_set { |at, _value| at }
      not_times = checked.reject { |at, _value| real.include?(at) }.map { |at, _value| Problem.new("not_a_time", at) }
      backwards = timed.select { |row, at| changed_before_added?(row, at, real) }.map { |_row, at| Problem.new("changed_before_added", "#{at}/changed_at") }
      long = version >= 4 ? long_deck_names(data, failed) : []
      failed = failed | long.to_set(&:at)
      repeats = lots.select { |lot, index| identity_readable?(lot, "/lots/#{index}", failed) }.group_by { |lot, _index| identity(lot, version) }.values
        .flat_map { |group| group.drop(1).map { |_lot, index| Problem.new("duplicate_lot", "/lots/#{index}") } }
      proxies = version >= 4 && data["proxies"].is_a?(Array) ? data["proxies"].each_with_index.select { |proxy, _index| proxy.is_a?(Hash) } : []
      long + not_times + backwards + repeats + unlisted_places(data, lots, failed, version) + (version >= 2 ? repeated_locations(data, failed, version) : []) +
        repeated_proxies(proxies, failed) + (version >= 4 ? unlisted_proxy_decks(data, proxies, failed) : []) + repeated_wishes(data, failed, version)
    end

    # The decks whose well-formed name is over MAX_LENGTH code points once normalised (NFC): U+0344 and others decompose to
    # more than they were, so the schema's maxLength, which counts the name as written, lets them through, and no bulk write
    # may reach a name the database's length check refuses (spec 062 AC-6.7b). A rule of the format, not the reader's as a
    # place's is, because the examples spec asks every invalid example for exactly its problem here. Only the first
    # MAX_LOCATIONS decks are read, and none when the list failed (too long, or not a list).
    def self.long_deck_names(data, failed)
      return [] unless data["decks"].is_a?(Array) && !failed.include?("/decks")

      data["decks"].first(MAX_LOCATIONS).each_with_index.filter_map do |deck, index|
        at = "/decks/#{index}/name"
        next unless deck.is_a?(Hash) && deck["name"].is_a?(String) && !failed.include?("/decks/#{index}") && !failed.include?(at)

        Problem.new("maxLength", at) if Location::Name.normalise(deck["name"]).length > Location::Name::MAX_LENGTH
      end
    end

    # The lots whose location names a place or a deck the file doesn't list, compared by comparison key: a string against the
    # file's locations (version 3), an object's deck against the file's decks (version 4, spec 062 AC-6.10), and a borrowed
    # lot's source, when it has one, against the file's locations (spec 142). Whether the zone
    # key is one of the deck's format is the reader's (it depends on this instance's registrations). A lot whose location
    # failed the schema has nothing to compare, as a lot whose identity can't be read isn't compared, and neither has any
    # lot against a list that failed (an over-long list is refused at the header; none of it is folded here, spec 029 review M1).
    def self.unlisted_places(data, lots, failed, version)
      return [] unless version >= 3

      places = listed_keys(data, "locations", failed, version)
      decks = listed_keys(data, "decks", failed, version) if version >= 4
      lots.filter_map do |lot, index|
        location = lot["location"]
        at = "/lots/#{index}/location"
        name, keys = named_by(location, places, decks, version)
        next unless name && keys && !location_failed?(location, at, failed)

        Problem.new("unknown_location", at) unless keys.include?(Location::Name.key(Location::Name.normalise(name)))
      end
    end

    # The name a lot's location refers to, and the keys of the list it has to be in; nil when it refers to none. Only version
    # 5 has a borrowed lot, whose name is its source's.
    def self.named_by(location, places, decks, version)
      case location
      when String then [ location, places ]
      when Hash then version >= 5 && Location::Placement.borrowed?(location) ? [ location["from"], places ] : [ location["deck"], decks ]
      end
    end

    # The comparison keys of the names in the file's list +list+ ("locations" or "decks"), or nil when the list failed.
    def self.listed_keys(data, list, failed, version)
      return unless data[list].is_a?(Array) && !failed.include?("/#{list}")

      names = data[list].filter_map { |item| item["name"] if item.is_a?(Hash) }
      # A name written longer than a name may be fails the schema, which refuses the file, so none is normalised here.
      names.reject { |name| name.is_a?(String) && name.length > Location::Name::MAX_LENGTH }.filter_map { |name| place_key(name, version) }.to_set
    end

    # Whether the location at +at+ is one of the failed pointers, or (an object) has a failed deck, zone or other key.
    def self.location_failed?(location, at, failed)
      failed.include?(at) || (location.is_a?(Hash) && (location.keys | %w[deck zone]).any? { |key| failed.include?("#{at}/#{cut_key(key)}") })
    end

    # The locations, then (from version 4) the decks, whose comparison key an earlier one already has (spec 029 decision 9,
    # spec 062 AC-6.8): the key of the name after normalisation and case folding, places being judged first so that a place
    # is never the later entry. A name that fails the schema has no key to compare, as a lot whose identity can't be read
    # isn't compared, and a list that failed isn't walked.
    def self.repeated_locations(data, failed, version)
      seen = Set.new
      (version >= 4 ? %w[locations decks] : %w[locations]).flat_map do |list|
        next [] unless data[list].is_a?(Array) && !failed.include?("/#{list}")

        data[list].each_with_index.filter_map do |item, index|
          at = "/#{list}/#{index}"
          next unless item.is_a?(Hash) && item["name"].is_a?(String) && !failed.include?(at) && !failed.include?("#{at}/name")

          Problem.new("duplicate_location", at) unless seen.add?(Location::Name.key(Location::Name.normalise(item["name"])))
        end
      end
    end

    # The second and later proxies of one identity (spec 068, `duplicate_proxy`): the deck by comparison key, so "Izzet" and
    # "izzet" are one deck. A proxy whose identity fields failed the schema has nothing to compare, as a lot's doesn't.
    def self.repeated_proxies(proxies, failed)
      readable = proxies.select { |proxy, index| proxy_identity_readable?(proxy, "/proxies/#{index}", failed) }
      readable.group_by { |proxy, _index| proxy_identity(proxy) }.values
        .flat_map { |group| group.drop(1).map { |_proxy, index| Problem.new("duplicate_proxy", "/proxies/#{index}") } }
    end

    # The proxies whose deck isn't one of the file's decks, by comparison key (`unknown_location`, at the proxy's `deck`): a
    # proxy whose deck failed the schema has nothing to compare, and none is compared against a list that failed.
    def self.unlisted_proxy_decks(data, proxies, failed)
      keys = listed_keys(data, "decks", failed, 4) or return []

      proxies.filter_map do |proxy, index|
        at = "/proxies/#{index}"
        next if failed.include?(at) || failed.include?("#{at}/deck")

        Problem.new("unknown_location", "#{at}/deck") unless keys.include?(Location::Name.key(Location::Name.normalise(proxy["deck"])))
      end
    end

    # What identifies a proxy (spec 068): the deck's comparison key, the zone key, the entry's type and source id, the finish.
    #
    # @param proxy [Hash] a proxy of the file whose identity fields passed the schema
    # @return [Array] five values
    def self.proxy_identity(proxy)
      [ Location::Name.key(Location::Name.normalise(proxy["deck"])), proxy["zone"], proxy.dig("entry", "collectible_type"), proxy.dig("entry", "source_id"), proxy["finish"] ]
    end

    # Whether the proxy at +at+ has an identity to compare: none of its identity fields is among the +failed+ pointers.
    #
    # @return [Boolean]
    def self.proxy_identity_readable?(proxy, at, failed)
      !failed.include?(at) && PROXY_IDENTITY_FIELDS.none? { |field| failed.include?("#{at}/#{field}") }
    end

    # The second and later wishes of one identity (spec 116, `duplicate_wish`). A wish whose identity fields failed the schema
    # has nothing to compare, as a lot's doesn't.
    def self.repeated_wishes(data, failed, version)
      return [] unless version >= 5 && data["wishes"].is_a?(Array)

      readable = data["wishes"].each_with_index.select { |wish, index| wish_identity_readable?(wish, "/wishes/#{index}", failed) }
      readable.group_by { |wish, _index| wish_identity(wish) }.values
        .flat_map { |group| group.drop(1).map { |_wish, index| Problem.new("duplicate_wish", "/wishes/#{index}") } }
    end

    # What identifies a wish (spec 116 decision 3): a printing wish by its printing and finish, whatever card it names; an
    # any-printing wish by its card and finish. The first value keeps the two kinds from ever comparing equal.
    #
    # @param wish [Hash] a wish of the file whose identity fields passed the schema
    # @return [Array(String, String, String, String)] "entry" or "identity", the collectible type, the source id, the finish
    #   (nil for any finish)
    def self.wish_identity(wish)
      kind = wish["entry"].is_a?(Hash) ? "entry" : "identity"
      [ kind, *wish[kind].values_at("collectible_type", "source_id"), wish["finish"] ]
    end

    # A wish's stored note as a file writes it (spec 116 AC-1.7): without U+0000, which the format refuses, and nil when what
    # is left holds nothing the format counts as text, so no stored note makes its own account's file ill-formed.
    #
    # @param note [String, nil]
    # @return [String, nil]
    def self.written_note(note)
      text = note.to_s.delete("\0")
      text unless text.match?(BLANK_NOTE)
    end

    # A wish's or a lot's `changed_at` as a file writes it (spec 116 FR-2, spec 147 AC-2.1): the later of its two times, as
    # the format refuses a change before the addition and a stored row can hold one (applied with times in the future and
    # then edited, or a clock set back), so no stored times make its own account's file ill-formed.
    #
    # @param added [Time] when the stored row was added
    # @param changed [Time] when it was last changed
    # @return [Time]
    def self.written_changed_at(added, changed) = [ added, changed ].max

    # Whether the wish at +at+ has an identity to compare: it is an object, and none of its identity fields is among the
    # +failed+ pointers. A printing wish's card is information only, so its failures don't count.
    #
    # @param wish [Object] an item of the file's `wishes`
    # @param at [String] its JSON pointer
    # @param failed [Set<String>] the pointers that failed the schema
    # @return [Boolean]
    def self.wish_identity_readable?(wish, at, failed)
      return false unless wish.is_a?(Hash) && !failed.include?(at)

      fields = wish["entry"].is_a?(Hash) ? WISH_IDENTITY_FIELDS : WISH_IDENTITY_FIELDS + WISH_CARD_FIELDS
      fields.none? { |field| failed.include?("#{at}/#{field}") }
    end

    def self.non_finite?(value)
      case value
      when Float then !value.finite?
      when Hash then value.each_value.any? { |item| non_finite?(item) }
      when Array then value.any? { |item| non_finite?(item) }
      else false
      end
    end

    def self.changed_before_added?(row, at, real)
      real.include?("#{at}/added_at") && real.include?("#{at}/changed_at") && row["changed_at"] < row["added_at"]
    end

    def self.moment?(value)
      year, month, day, hour, minute, second = value.match(TIME).captures.map(&:to_i)
      Date.valid_date?(year, month, day) && hour < 24 && minute < 60 && second < 60
    end

    private_class_method :non_finite?, :limit_passed, :skip_string, :schema_problems, :row_problems, :bounded, :referenced, :field_definitions, :bounded_object, :as_it_is?,
                         :cut_key, :short_enough, :price_form?,
                         :names_over_limit?, :cut_names, :over_limit_problem, :problems_from, :rule_problems, :long_deck_names, :unlisted_places,
                         :listed_keys, :named_by, :location_failed?, :place_key, :repeated_locations, :repeated_proxies, :unlisted_proxy_decks, :repeated_wishes,
                         :changed_before_added?, :moment?
  end
end

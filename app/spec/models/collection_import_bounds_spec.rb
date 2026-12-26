require "rails_helper"

# Spec 147 Story 1: a hostile or damaged file gets an answer, not an error or a wait.
# rubocop:disable RSpec/DescribeClass, RSpec/MultipleMemoizedHelpers -- a behaviour of the reader, the rules and the apply, with a collector, their household and a card
RSpec.describe "Import bounds", type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:shared) { user.membership.household.ensure_shared_account! }
  let(:entry) { import_printing }
  let(:long) { "x" * 5_000 }

  def read(data, into: account) = CollectionImport.new(account: into, user:, file: import_io(data))
  def reasons(rows) = rows.map { |row| row.problems.map(&:reason) }
  def rules_of(data) = ExportFormat::Rules.problems_in(data).map { |problem| [ problem.rule, problem.at ] }

  # A lot of a version 5 file in no place, with +changes+ merged in, and +source+ in its entry.
  def lot(location: nil, source: {}, **changes)
    row = import_row(entry, location:).merge(changes.stringify_keys)
    row.merge("entry" => row["entry"].merge(source.stringify_keys))
  end

  def proxy(source: {}, **changes)
    { "deck" => "Izzet", "zone" => "main", "entry" => import_entry(entry).merge(source.stringify_keys), "finish" => nil,
      "quantity" => 1 }.merge(changes.stringify_keys)
  end

  def file(lots = [], **fields) = import_file_v5(user, lots, **fields)

  describe "a source id that can match nothing (AC-1.1)" do
    # A query of more than 999 bind values is run again with them quoted into the statement, where SQLite refuses U+0000.
    it "reads a lot's U+0000 source id as not in the catalog, among enough others to fill a query", :aggregate_failures do
      lots = Array.new(999) { |index| lot(source: { source_id: index.zero? ? "gone\u0000" : "gone-#{index}" }) }

      import = read(file([ lot, *lots ]))

      expect(reasons(import.problem_rows)).to eq([ [ "Not in this instance's catalog" ] ] * 999)
    end

    it "reads a proxy's U+0000 source id the same way", :aggregate_failures do
      proxies = Array.new(999) { |index| proxy(source: { source_id: index.zero? ? "gone\u0000" : "gone-#{index}" }) }

      import = read(file(decks: [ "Izzet" ], proxies: [ proxy, *proxies ]))

      expect(reasons(import.proxy_problem_rows)).to eq([ [ "Not in this instance's catalog" ] ] * 999)
    end

    it "puts no source id over 1,000 characters in a query", :aggregate_failures do
      data = file([ lot, lot(source: { source_id: long }) ], decks: [ "Izzet" ], proxies: [ proxy(source: { source_id: long }) ])
      longest = 0
      listener = lambda do |*, payload|
        binds = payload[:type_casted_binds]
        binds = binds.call if binds.respond_to?(:call)
        longest = [ longest, *Array(binds).grep(String).map(&:length) ].max
      end

      import = ActiveSupport::Notifications.subscribed(listener, "sql.active_record") { read(data) }

      expect(longest).to be <= 1_000
      expect(reasons(import.problem_rows + import.proxy_problem_rows)).to eq([ [ "Not in this instance's catalog" ] ] * 2)
    end
  end

  describe "what the schema is handed (AC-1.2)" do
    # Every string and key the schema of version 5 is asked to judge while +data+ is read.
    def handed(data)
      strings = []
      collect = lambda do |value|
        case value
        when Hash then value.each { |key, item| collect.(key) && collect.(item) }
        when Array then value.each { |item| collect.(item) }
        when String then strings << value
        end
        true
      end
      %i[schemer lot_schemer proxy_schemer wish_schemer].each do |name|
        schemer = ExportFormat::Rules.public_send(name, 5)
        allow(schemer).to receive(:validate).and_wrap_original do |validate, judged|
          collect.(judged)
          validate.call(judged)
        end
      end
      ExportFormat::Rules.problems_in(data)
      strings
    end

    # Every string of a value, replaced by +with+.
    def lengthened(value, with)
      case value
      when Hash then value.to_h { |key, item| [ key, key == "format" ? item : lengthened(item, with) ] }
      when Array then value.map { |item| lengthened(item, with) }
      when String then with
      else value
      end
    end

    let(:wish) { import_wish(entry, finish: "foil", note: "For the cube", max_price: "1.00") }
    let(:whole) do
      file([ lot(location: "Box"), lot(location: { "deck" => "Izzet", "zone" => "main" }), lot(location: { "borrowed_by" => "Sam", "from" => "Box" }) ],
        locations: [ "Box" ], decks: [ "Izzet" ], proxies: [ proxy ], wishes: [ wish ])
    end

    it "is nothing over 1,000 characters, wherever in the file the string is", :aggregate_failures do
      data = lengthened(whole.except("format"), "y" * 5_000).merge("format" => "collector-export")

      strings = handed(data)

      expect(strings.size).to be > 50
      expect(strings.map(&:length).max).to be <= 1_000
    end

    it "bounds a household collection's name too" do
      data = file.merge("profile" => { "household_name" => long })

      expect(handed(data).map(&:length).max).to be <= 1_000
    end
  end

  describe "how a long string is judged (AC-1.3)" do
    let(:base) do
      file([ lot ], locations: [ "Box" ], decks: [ "Izzet" ], proxies: [ proxy ])
    end

    # +base+ with +value+ at +path+.
    def with(path, value)
      data = JSON.parse(JSON.generate(base))
      path[0...-1].reduce(data) { |node, step| node[step] }[path.last] = value
      data
    end

    # A location or deck name, and the borrower's: each has a maxLength, so a long one is that and nothing else.
    it "judges a string over its maxLength once, as over it", :aggregate_failures do
      bad = "#{"x" * 5_000}\t"
      {
        [ "locations", 0, "name" ] => "/locations/0/name",
        [ "decks", 0, "name" ] => "/decks/0/name",
        [ "lots", 0, "location" ] => "/lots/0/location",
        [ "proxies", 0, "deck" ] => "/proxies/0/deck"
      }.each do |path, at|
        expect(rules_of(with(path, bad)).select { |_rule, where| where == at }).to eq([ [ "maxLength", at ] ]), at
      end
      expect(rules_of(with([ "lots", 0, "location" ], { "deck" => bad, "zone" => "main" }))).to eq([ [ "maxLength", "/lots/0/location/deck" ] ])
      expect(rules_of(with([ "lots", 0, "location" ], { "borrowed_by" => "#{long}\u0000", "from" => bad })))
        .to eq([ [ "maxLength", "/lots/0/location/borrowed_by" ], [ "maxLength", "/lots/0/location/from" ] ])
    end

    def long_and_short
      spaces = " " * 5_000
      nines = "9" * 5_000
      [
        [ [ "profile", "name" ], spaces, " " ], [ [ "profile", "email_address" ], spaces, " " ],
        [ [ "profile", "collection_view" ], spaces, " " ], [ [ "profile" ], { "household_name" => spaces }, { "household_name" => " " } ],
        [ [ "currency" ], "A" * 5_000, "AAAA" ], [ [ "exported_at" ], "2026-10-01T10:00:00Z#{spaces}", "x" ],
        [ [ "decks", 0, "format" ], spaces, " " ], [ [ "decks", 0, "collectible_type" ], spaces, " " ],
        [ [ "lots", 0, "finish" ], spaces, " " ], [ [ "lots", 0, "condition" ], spaces, " " ],
        [ [ "lots", 0, "price_paid" ], nines, "9" ], [ [ "lots", 0, "price_paid" ], "#{nines}.00", "1.00" ],
        [ [ "lots", 0, "added_at" ], spaces, "x" ], [ [ "lots", 0, "entry", "source_id" ], spaces, " " ],
        [ [ "lots", 0, "entry", "name" ], spaces, " " ], [ [ "lots", 0, "entry", "set_code" ], spaces, " " ],
        [ [ "lots", 0, "location" ], { "deck" => "Izzet", "zone" => spaces }, { "deck" => "Izzet", "zone" => " " } ],
        [ [ "proxies", 0, "zone" ], spaces, " " ], [ [ "proxies", 0, "finish" ], spaces, " " ],
        [ [ "proxies", 0, "entry", "language" ], spaces, " " ]
      ]
    end

    it "judges any other long string as it judges a short one of its kind", :aggregate_failures do
      long_and_short.each do |path, big, small|
        expected = rules_of(with(path, small))

        expect(rules_of(with(path, big))).to eq(expected), "#{path.join(".")} #{small.inspect}"
      end
    end
  end

  describe "a key no field names (AC-1.4, AC-1.15)" do
    let(:place) { { "deck" => "Izzet", "zone" => "main" } }
    let(:key) { "k" * 5_000 }

    def with_keys(extra) = read(file([ lot(location: place.merge(extra)) ], decks: [ "Izzet" ], proxies: [ proxy.merge(extra) ]))

    it "names the key cut to 60 characters", :aggregate_failures do
      import = with_keys(key => 1)

      expect(reasons(import.problem_rows)).to eq([ [ "location.#{"k" * 60}… isn't valid" ] ])
      expect(reasons(import.proxy_problem_rows)).to eq([ [ "#{"k" * 60}… isn't valid" ] ])
    end

    it "reports ten such keys at most", :aggregate_failures do
      import = with_keys((1..100).to_h { |index| [ "extra#{index}", 1 ] })

      expect(import.problem_rows.map { |row| row.problems.size }).to eq([ 10 ])
      expect(import.proxy_problem_rows.map { |row| row.problems.size }).to eq([ 10 ])
    end

    it "makes a problem row, not a refusal, of a key with a line break", :aggregate_failures do
      import = with_keys("a\nb" => 1)

      expect(import.refused?).to be(false)
      expect([ import.problem_rows.size, import.proxy_problem_rows.size ]).to eq([ 1, 1 ])
    end

    it "makes a problem row, not a refusal, of an empty key, and names it \"\" (#601)", :aggregate_failures do
      import = with_keys("" => 1)

      expect(import.refused?).to be(false)
      expect(reasons(import.problem_rows)).to eq([ [ "location.\"\" isn't valid" ] ])
      expect(reasons(import.proxy_problem_rows)).to eq([ [ "\"\" isn't valid" ] ])
    end

    # No file can give a lot or a wish this pointer today, as both ignore unknown keys, so the patterns are asked directly.
    it "reads a pointer ending in a slash as one of its row, in every list of rows (#601)" do
      patterns = { "lots" => CollectionImport::ROW, "proxies" => CollectionImport::ProxyRows::PROXY_ROW, "wishes" => CollectionImport::WishRows::WISH_ROW }

      expect(patterns.map { |list, pattern| pattern.match("/#{list}/0/")&.captures }).to eq([ [ "0", "" ] ] * 3)
    end
  end

  describe "a price of millions of digits (AC-1.5)" do
    # What a conversion costs depends on how Ruby was built, so the calls are watched and not the clock.
    it "is too large to record, without being converted", :aggregate_failures do
      data = file([ lot(price_paid: "#{"9" * 30_000_000}.00") ])
      converted = []
      watch = TracePoint.new(:c_call) do |call|
        converted << call.self.length if call.method_id == :to_i && call.self.is_a?(String) && call.self.length > 1_000
      end

      import = watch.enable { read(data) }

      expect(converted).to eq([])
      expect(reasons(import.problem_rows)).to eq([ [ "price_paid is too large to record" ] ])
    end
  end

  describe "the names of a row with a problem (AC-1.6)" do
    let(:data) do
      lots = [ lot(location: long), lot(location: { "deck" => long, "zone" => long }), lot(location: { "borrowed_by" => long, "from" => long }) ]
      file(lots, decks: [ "Izzet" ], proxies: [ proxy(deck: long), proxy(zone: long) ])
    end

    it "normalises no long string", :aggregate_failures do
      allow(Location::Name).to receive(:normalise).and_call_original

      import = read(data, into: shared)

      expect([ import.problem_rows.size, import.proxy_problem_rows.size ]).to eq([ 3, 2 ])
      expect(Location::Name).not_to have_received(:normalise).with(satisfy { |text| text.to_s.length > 1_000 })
    end

    # A name over the 60 characters a name may have is long too, and a file holds tens of thousands of such rows.
    it "normalises no name longer than a name may be", :aggregate_failures do
      name = "x#{" " * 500}x"
      data = file([ lot(location: { "deck" => name, "zone" => "main" }) ], decks: [ "Izzet" ], proxies: [ proxy(deck: name) ])
      listed = data.merge("decks" => [ *data["decks"], data["decks"].first.merge("name" => name) ], "locations" => [ { "name" => name } ])
      allow(Location::Name).to receive(:normalise).and_call_original

      expect(read(data, into: shared).problem_rows.size).to eq(1)
      expect(read(listed, into: shared).refused?).to be(true)
      expect(Location::Name).not_to have_received(:normalise).with(satisfy { |text| text.to_s.length > 60 })
    end

    it "writes each row's place with no more than 1,000 characters of a value" do
      import = read(data, into: shared)

      described = (import.problem_rows + import.proxy_problem_rows).map(&:described)
      places = described.flat_map { |row| row.values_at(:location, :borrowed, :place) }.compact

      expect(places.map(&:length).max).to be <= 2_003
    end

    it "gives a row's card name cut to 1,000 characters", :aggregate_failures do
      import = read(file([ lot(quantity: 0, source: { name: long }) ], decks: [ "Izzet" ], proxies: [ proxy(quantity: 0, source: { name: long }) ]))

      expect([ import.problem_rows.first.name.length, import.proxy_problem_rows.first.name.length ]).to eq([ 1_000, 1_000 ])
    end
  end

  describe "a field its version doesn't define (AC-1.10, AC-1.11)" do
    let(:locations) { [ { "borrowed_by" => "Sam" }, {}, { "deck" => "Izzet", "zone" => "main" }, "Box", 5 ] }
    let(:decks) { [ 5, "x", [ nil ], [ { "name" => "unread" } ], { "name" => "unread" } ] }

    def old_file(version, location, **fields)
      import_file(user, [ import_row(entry, location:) ], format_version: version, **fields.merge(version > 1 ? { locations: [] } : {}))
    end

    it "previews a version 1 or 2 file whatever its lot's location and its decks key hold", :aggregate_failures do
      [ 1, 2 ].product(locations, decks).each do |version, location, deck_key|
        import = read(old_file(version, location, decks: deck_key))

        expect([ import.refused?, import.problem_rows.size, import.applicable? ]).to eq([ false, 0, true ]), "#{version} #{location.inspect} #{deck_key.inspect}"
      end
    end

    it "applies such a lot in no location", :aggregate_failures do
      [ 1, 2 ].each do |version|
        account.lots.delete_all
        upload = store_import!(account:, data: old_file(version, { "borrowed_by" => "Sam" }), forced: true)

        result = CollectionImport::Apply.new(account: account.reload, fingerprint: upload.fingerprint, confirmed: true).call

        expect(result.outcome).to eq(:applied)
        expect(account.lots.pluck(:location_id)).to eq([ nil ])
      end
    end

    it "reads nothing under a decks or proxies key of a version 1 to 3 file", :aggregate_failures do
      allow(Location::Name).to receive(:normalise).and_call_original

      [ 1, 2, 3 ].each do |version|
        read(old_file(version, nil, decks: [ { "name" => "unread" } ], proxies: [ { "deck" => "unread" } ]))
      end

      expect(Location::Name).not_to have_received(:normalise).with("unread")
    end
  end

  # A version 4 file has no borrowed form: `borrowed_by` there is a key no field names, however many others stand before it.
  describe "a borrower named in a version 4 file (AC-1.3, AC-1.4)" do
    let(:others) { (0..9).to_h { |index| [ "k#{index}", 1 ] } }

    def old_file(*names)
      lots = names.map { |name| import_row(entry, location: { "deck" => "Izzet", "zone" => "main" }.merge(others, "borrowed_by" => name)) }
      import_file_v4(user, lots, decks: [ "Izzet" ])
    end

    it "is never normalised", :aggregate_failures do
      allow(Location::Name).to receive(:normalise).and_call_original

      import = read(old_file("x " * 2_000))

      expect(import.problem_rows.map { |row| row.problems.size }).to eq([ 10 ])
      expect(Location::Name).not_to have_received(:normalise).with(satisfy { |text| text.to_s.length > 1_000 })
    end

    it "gives no lot an identity to share with another" do
      expect(rules_of(old_file("Sam", "Sam")).map(&:first)).not_to include("duplicate_lot")
    end

    it "places a lot by its deck and zone alone" do
      lot = import_row(entry, location: { "deck" => "Izzet", "zone" => "main", "borrowed_by" => "Sam" })

      expect(ExportFormat::Rules.identity(lot, 4).last).to eq([ "izzet", "main" ])
    end
  end

  describe "lists over the limit (AC-1.12, AC-1.13)" do
    def named(count) = Array.new(count) { |index| { "name" => index < 500 ? "Place #{index}" : "past the limit" } }

    it "judges no name past the first 500, by the schema or any other rule", :aggregate_failures do
      allow(Location::Name).to receive(:normalise).and_call_original
      data = file([ lot(location: "Place 1") ]).merge("locations" => named(502), "decks" => [])

      import = read(data)

      expect([ import.refused?, import.refusal.rule ]).to eq([ true, "too_many_locations" ])
      expect(Location::Name).not_to have_received(:normalise).with("past the limit")
    end

    it "does the same for a version 2 file's locations" do
      allow(Location::Name).to receive(:normalise).and_call_original

      read(import_file_v2(user, []).merge("locations" => named(502)))

      expect(Location::Name).not_to have_received(:normalise).with("past the limit")
    end

    it "cuts the lists and checks the rows apart when lots is missing or isn't a list", :aggregate_failures do
      schemer = ExportFormat::Rules.schemer(5)
      shells = []
      allow(schemer).to receive(:validate).and_wrap_original do |validate, shell|
        shells << shell
        validate.call(shell)
      end
      missing = file(proxies: [ proxy(quantity: 0) ], wishes: [ {} ]).except("lots").merge("locations" => named(502))

      [ missing, missing.merge("lots" => 5) ].each { |data| read(data) }

      expect(shells.map { |shell| [ shell["locations"].size, shell["proxies"], shell["wishes"] ] }).to eq([ [ 500, [], [] ] ] * 2)
    end

    # The lists are cut, so no file gives this many; what is shown is that finding the first doesn't look each one up again,
    # which for this many takes far longer than the bound (AC-1.14).
    it "finds the first of many problems outside the rows without looking each one up again", :aggregate_failures do
      many = Array.new(30_000) { |index| ExportFormat::Rules::Problem.new("duplicate_location", "/locations/#{index}") }
      first = ExportFormat::Rules::Problem.new("pattern", "/currency")
      allow(ExportFormat::Rules).to receive(:problems_in).and_return([ *many, first ])
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      import = read(file)

      expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be < 20
      expect(import.refusal.at).to eq("/currency")
    end
  end

  describe "very many rows the schema refuses (AC-1.16)" do
    def bad_lots(count) = Array.new(count) { lot(quantity: 0) }

    # Every row handed to a row's schema while the block runs.
    def rows_checked
      checked = []
      %i[lot_schemer proxy_schemer wish_schemer].each do |name|
        schemer = ExportFormat::Rules.public_send(name, 5)
        allow(schemer).to receive(:validate).and_wrap_original do |validate, row|
          checked << row
          validate.call(row)
        end
      end
      yield
      checked.size
    end

    it "refuses the file whole past 1,000, counting every list, and checks no row after that", :aggregate_failures do
      data = file(bad_lots(999), decks: [ "Izzet" ], proxies: [ proxy(quantity: 0) ], wishes: Array.new(10) { {} })
      allow(Location::Name).to receive(:normalise).and_call_original
      import = nil

      expect(rows_checked { import = read(data) }).to eq(1_001)
      expect([ import.refused?, import.refusal.rule, import.rows ]).to eq([ true, "too_many_bad_rows", [] ])
      expect(import.refusal.reason).to eq("This file isn't a well-formed export: more than 1,000 of its rows have problems.")
      expect(Location::Name).not_to have_received(:normalise)
    end

    it "lists the rows at 1,000, not counting those only this instance can't resolve", :aggregate_failures do
      unknown = Array.new(1_000) { |index| lot(source: { source_id: "gone-#{index}" }) }

      import = read(file(bad_lots(1_000) + unknown))

      expect([ import.refused?, import.problem_rows.size ]).to eq([ false, 2_000 ])
    end

    it "lists the rows that only a rule the schema can't state refuses, however many" do
      import = read(file(Array.new(1_002) { lot }))

      expect([ import.refused?, import.problem_rows.size ]).to eq([ false, 1_001 ])
    end

    it "refuses the same file at the apply" do
      upload = store_import!(account:, data: file(bad_lots(1_001)), forced: true)

      result = CollectionImport::Apply.new(account: account.reload, fingerprint: upload.fingerprint, confirmed: true).call

      expect([ result.outcome, result.import.refusal.rule ]).to eq([ :refused, "too_many_bad_rows" ])
    end
  end

  it "reads a file of up to 1,000,000 objects and arrays (AC-1.17)" do
    expect(ExportFormat::Rules::MOST_CONTAINERS).to eq(1_000_000)
  end

  describe "very many objects and arrays (AC-1.17)" do
    before { stub_const("ExportFormat::Rules::MOST_CONTAINERS", 20) }

    # An object holding an array of empty objects: +count+ objects and arrays in all.
    def holding(count) = %({"a": [#{Array.new(count - 2, "{}").join(",")}]})

    it "refuses a file over the limit before it is parsed", :aggregate_failures do
      allow(JSON).to receive(:parse).and_call_original

      expect(ExportFormat::Rules.parse(holding(21))).to eq([ nil, ExportFormat::Rules::Problem.new("too_many_values", "") ])
      expect(JSON).not_to have_received(:parse)
      expect(read(holding(21)).refusal.reason)
        .to eq("This file holds more than 1,000,000 objects and lists, so it can't be an export Wyrm's Hoard reads.")
    end

    it "reads a file at the limit, and counts no brace or bracket inside a string or a key", :aggregate_failures do
      expect(ExportFormat::Rules.parse(holding(20)).last).to be_nil
      expect(ExportFormat::Rules.parse(JSON.generate("{[" * 50 => "[{\"\\" * 50)).last).to be_nil
    end
  end
end
# rubocop:enable RSpec/DescribeClass, RSpec/MultipleMemoizedHelpers

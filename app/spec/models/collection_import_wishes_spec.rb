require "rails_helper"

# Spec 116 Story 2: how a version 5 file's wishes are read and judged.
RSpec.describe CollectionImport, "#wishes", type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }

  def read(data) = described_class.new(account:, file: import_io(data))
  def with(*wishes) = read(import_file_v5(user, [], wishes:))
  def problems(import) = import.wish_rows.map { |row| row.problems.map { |problem| [ problem.rule, problem.at, problem.reason ] } }
  def reasons(import) = import.wish_rows.map { |row| row.problems.map(&:reason) }
  def changed(wish, field, **values) = wish.merge(field => wish[field].merge(values.stringify_keys))

  it "reads a version 5 file's wishes and resolves each, a printing wish by its entry alone", :aggregate_failures do
    entry = import_printing
    card = create(:catalog_identity, name: "Serra Angel")
    another = create(:catalog_identity, external_key: "another-card")
    printing = changed(import_wish(entry, finish: "foil", quantity: 3), "identity", source_id: another.external_key)

    import = with(printing, import_wish(card, note: "For the cube"))

    expect([ import.refused?, import.wishes_counted?, reasons(import) ]).to eq([ false, true, [ [], [] ] ])
    expect(import.wish_rows.map { |row| import.wish_target(row) }).to eq([ [ entry.catalog_identity_id, entry.id ], [ card.id, nil ] ])
    expect(import.wish_rows.map(&:number)).to eq([ 1, 2 ])
    expect(import.wish_problem_rows).to eq([])
  end

  it "says what each wish is, as the file writes it", :aggregate_failures do
    entry = import_printing(name: "Lightning Bolt", number: "117", set: create(:catalog_set, code: "2xm"))
    card = create(:catalog_identity, name: "Serra Angel")

    printing, any = with(import_wish(entry, finish: "foil", quantity: 3), import_wish(card, note: "For the cube")).wish_rows

    expect([ printing.printing?, printing.name, printing.collectible_type, printing.quantity, printing.finish, printing.note ])
      .to eq([ true, "Lightning Bolt", "mtg", 3, "foil", nil ])
    expect(printing.described).to eq(set_code: "2xm", collector_number: "117", language: "en", finish: "foil", any_finish: false, any_printing: false)
    expect([ any.printing?, any.name, any.entry, any.card["source_id"], any.note ]).to eq([ false, "Serra Angel", {}, card.external_key, "For the cube" ])
    expect(any.described).to eq(set_code: nil, collector_number: nil, language: nil, finish: nil, any_finish: true, any_printing: true)
  end

  it "reads no wishes for a version 4 file", :aggregate_failures do
    import = read(import_file_v4(user, [], wishes: [ { "quantity" => 0 } ]))

    expect([ import.refused?, import.wishes_counted?, import.wish_rows, import.wish_problem_rows ]).to eq([ false, false, [], [] ])
  end

  it "makes a problem row, never a refusal, of a malformed or repeated wish", :aggregate_failures do
    entry = import_printing
    wish = import_wish(entry)
    other = import_wish(entry, finish: "foil")

    import = with(wish, other.merge("quantity" => 10_000), import_wish(entry.identity, note: " "), 5, wish.merge("quantity" => 2),
      import_wish(entry.identity, finish: "foil").except("note"))

    expect(import.refused?).to be(false)
    expect(reasons(import)).to eq([ [], [ "quantity isn't valid" ], [ "note isn't valid" ], [ "This row isn't a wish" ],
      [ "Same card, printing and finish as wish 1" ], [ "note is missing" ] ])
    expect(import.wish_problem_rows.map(&:number)).to eq([ 2, 3, 4, 5, 6 ])
    expect(import.wish_problem_counts).to include("Same card, printing and finish as an earlier wish" => 1, "quantity isn't valid" => 1)
  end

  it "makes a problem row of every invalid example problems.json places at a wish", :aggregate_failures do
    examples = ExportFormatRules.directory.join("examples")
    named = JSON.parse(examples.join("problems.json").read).select { |_name, entry| entry["at"].match?(%r{\A/wishes/\d}) }

    expect(named).not_to be_empty
    named.each do |name, entry|
      import = read(examples.join(name).binread)

      expect([ import.refused?, import.wish_problem_rows.flat_map(&:problems).map { |problem| [ problem.rule, problem.at ] } ])
        .to match([ false, include(entry.values_at("rule", "at")) ]), name
    end
  end

  it "lists the first problem rows and counts the rest", :aggregate_failures do
    stub_const("CollectionImport::LIST_LIMIT", 2)

    import = with(1, 2, 3)

    expect([ import.listed_wish_problem_rows.map(&:number), import.more_wish_problem_rows ]).to eq([ [ 1, 2 ], 1 ])
  end

  it "names an unknown type, printing and card", :aggregate_failures do
    entry = import_printing
    card = create(:catalog_identity)

    import = with(changed(import_wish(entry), "entry", collectible_type: "comics"), changed(import_wish(card), "identity", collectible_type: "comics"),
      changed(import_wish(entry), "entry", source_id: "gone"), changed(import_wish(card), "identity", source_id: "gone"))

    expect(problems(import)).to eq([
      [ [ "unknown_type", "/wishes/0/entry/collectible_type", "This instance doesn't collect comics" ] ],
      [ [ "unknown_type", "/wishes/1/identity/collectible_type", "This instance doesn't collect comics" ] ],
      [ [ "not_in_catalog", "/wishes/2/entry/source_id", "Not in this instance's catalog" ] ],
      [ [ "not_in_catalog", "/wishes/3/identity/source_id", "Not in this instance's catalog" ] ]
    ])
  end

  it "accepts a finish the instance knows and refuses another", :aggregate_failures do
    entry = create(:mtg_printing, finishes: %w[nonfoil]).entry
    create(:mtg_printing, finishes: %w[glossy])

    import = with(import_wish(entry, finish: "foil"), import_wish(entry.identity, finish: "foil"), import_wish(entry, finish: "glossy"),
      import_wish(entry, finish: "Foil "))

    expect(problems(import)).to eq([ [], [], [], [ [ "unknown_finish", "/wishes/3/finish", "Foil  isn't a finish this instance knows" ] ] ])
  end

  it "refuses a price over 99,999,999.99 as a problem wish, and accepts exactly that", :aggregate_failures do
    entry = import_printing

    import = with(import_wish(entry, max_price: "99999999.99"), import_wish(entry.identity, max_price: "100000000.00"))

    expect(problems(import)).to eq([ [], [ [ "price_too_large", "/wishes/1/max_price", "max_price is too large to record" ] ] ])
    expect(import.applicable?).to be(false)
  end

  # Converting that many digits to an integer takes far longer than the bound here.
  it "refuses a price of millions of digits without converting it", :aggregate_failures do
    data = import_file_v5(user, [], wishes: [ import_wish(import_printing, max_price: "#{"9" * 30_000_000}.00") ])
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    import = read(data)

    expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be < 20
    expect(reasons(import)).to eq([ [ "max_price is too large to record" ] ])
  end

  # A pattern's cost grows with the string and has the regexp timeout to fit in, so a slow machine raised on a long one
  # (spec 116 FR-3). What the validator is handed is what its patterns read, so this doesn't depend on the machine's speed.
  it "hands the schema no wish string longer than 1,000 characters", :aggregate_failures do
    schemer = ExportFormat::Rules.wish_schemer(5)
    handed = []
    allow(schemer).to receive(:validate).and_wrap_original do |validate, wish|
      handed << wish
      validate.call(wish)
    end
    wish = import_wish(import_printing)
    long = " " * 5_000
    wish = wish.merge("identity" => wish["identity"].transform_values { long }, "entry" => wish["entry"].transform_values { long },
      "finish" => long, "max_price" => "#{"9" * 5_000}.00", "note" => long, "added_at" => long, "changed_at" => long)

    with(wish)

    strings = handed.flat_map { |row| row.values.flat_map { |value| value.is_a?(Hash) ? value.values : value } }.grep(String)
    expect(strings.size).to eq(14)
    expect(strings.map(&:length).max).to be <= 1_000
  end

  # The preview writes these with `humanize` and `presence`, whose regexps have the same timeout to fit in.
  it "describes a wish for a list with no string longer than 1,000 characters" do
    wish = import_wish(import_printing)
    long = "x" * 5_000
    wish = wish.merge("entry" => wish["entry"].transform_values { long }, "finish" => long)

    described = with(wish).wish_rows.first.described

    expect(described.values.grep(String).map(&:length)).to eq([ 1_000 ] * 4)
  end

  # The rule and field of each problem of one wish with +value+ at +path+ of the file's wish.
  def judged(entry, path, value)
    wish = import_wish(entry)
    wish = path.size == 1 ? wish.merge(path.first => value) : changed(wish, path.first, path.last.to_sym => value)
    problems(with(wish)).first.map { |problem| problem.first(2) }
  end

  # A field of a wish, a long value for it and a short one of the same kind.
  def long_and_short
    nines = "9" * 5_000
    [
      [ %w[max_price], "#{nines}.00", "100000000.00" ], [ %w[max_price], nines, "100000000" ],
      [ %w[max_price], "0#{nines}.00", "0100000000.00" ], [ %w[max_price], "#{nines}a#{nines}.00", "9a9.00" ],
      [ %w[max_price], "#{nines}.00\n", "1.00\n" ], [ %w[finish], " " * 5_000, " " ], [ %w[finish], "\u3000" * 5_000, "\u3000" ],
      [ %w[finish], "#{" " * 5_000}glossy", " glossy" ], [ %w[identity source_id], "\u00A0" * 5_000, "\u00A0" ],
      [ %w[entry source_id], "\u2028" * 5_000, "\u2028" ], [ %w[entry name], " " * 5_000, " " ],
      [ %w[added_at], "2026-10-01T10:00:00Z#{" " * 5_000}", "x" ]
    ]
  end

  # Each long value is judged as its short twin is: by the same rule, at the same field.
  it "judges a long wish string as it judges a short one of its kind", :aggregate_failures do
    entry = import_printing

    long_and_short.each do |path, long, short|
      expected = judged(entry, path, short)

      expect(expected).not_to be_empty, path.join(".")
      expect(judged(entry, path, long)).to eq(expected), "#{path.join(".")} #{short.inspect}"
    end
  end

  it "lists a price too large beside the other reasons a wish can't be applied" do
    wish = changed(import_wish(create(:catalog_identity), max_price: "#{"9" * 30}.00"), "identity", source_id: "gone")

    expect(reasons(with(wish))).to eq([ [ "Not in this instance's catalog", "max_price is too large to record" ] ])
  end

  it "finds an unreal time and a change before the addition, on a wish" do
    unreal = import_wish(create(:catalog_identity), added_at: "2026-02-30T00:00:00Z", changed_at: "2026-10-01T10:00:00Z")
    backwards = import_wish(create(:catalog_identity, external_key: "another-card"), changed_at: "2026-09-30T10:00:00Z")

    expect(problems(with(unreal, backwards))).to eq([
      [ [ "not_a_time", "/wishes/0/added_at", "added_at isn't a real moment" ] ],
      [ [ "changed_before_added", "/wishes/1/changed_at", "changed_at is earlier than added_at" ] ]
    ])
  end

  it "restores a wish on a retired printing, a non-card printing and a card with no searchable printing", :aggregate_failures do
    retired = import_printing(retired_at: 1.day.ago)
    token = import_printing(kind: "token")
    card = create(:catalog_identity)

    import = with(import_wish(retired), import_wish(token), import_wish(card), import_wish(retired.identity))

    expect(reasons(import)).to eq([ [], [], [], [] ])
    expect(import.wish_rows.map { |row| import.wish_target(row).last }).to eq([ retired.id, token.id, nil, nil ])
  end

  it "refuses a version 5 file with no wishes list", :aggregate_failures do
    missing = read(import_file_v5(user, []).except("wishes"))
    wrong = read(import_file_v5(user, [], wishes: {}))

    expect([ missing.refusal.rule, missing.refusal.at, missing.refusal.reason ])
      .to eq([ "required", "/wishes", "This file isn't a well-formed export: wishes is missing." ])
    expect([ wrong.refusal.at, wrong.refusal.reason ]).to eq([ "/wishes", "This file isn't a well-formed export: wishes isn't valid." ])
    expect([ missing.wish_rows, wrong.wish_rows ]).to eq([ [], [] ])
  end

  # A query of more than 999 bind values is run again with them quoted into the statement, where SQLite refuses U+0000.
  it "reads a source id holding U+0000 as not in the catalog, among enough others to fill a query", :aggregate_failures do
    entry = import_printing
    [ [ import_wish(entry), "entry" ], [ import_wish(create(:catalog_identity)), "identity" ] ].each do |base, field|
      wishes = Array.new(999) { |index| changed(base, field, source_id: index.zero? ? "gone\u0000" : "gone-#{index}") }

      import = with(*wishes)

      expect(problems(import).first).to eq([ [ "not_in_catalog", "/wishes/0/#{field}/source_id", "Not in this instance's catalog" ] ])
      expect(import.wish_problem_rows.size).to eq(999)
    end
  end

  it "looks up in batches, not one statement per wish" do
    wishes = lambda do |count|
      Array.new(count) { |index| index.even? ? import_wish(import_printing) : import_wish(create(:catalog_identity)) }
    end
    few = import_file_v5(user, [], wishes: wishes.(3))
    many = import_file_v5(user, [], wishes: wishes.(30))
    account # built here, not inside the count

    expect(count_queries { read(many) }).to eq(count_queries { read(few) })
  end

  it "can't be applied with a problem wish", :aggregate_failures do
    entry = import_printing
    unknown = changed(import_wish(create(:catalog_identity)), "identity", source_id: "gone")

    import = read(import_file_v5(user, [ import_row(entry, location: nil) ], wishes: [ unknown ]))

    expect([ import.refused?, import.problem_rows, import.wish_problem_rows.map(&:number) ]).to eq([ false, [], [ 1 ] ])
    expect(import.applicable?).to be(false)
  end

  it "can be applied when every wish resolves" do
    entry = import_printing

    expect(read(import_file_v5(user, [ import_row(entry, location: nil) ], wishes: [ import_wish(entry), import_wish(create(:catalog_identity)) ])).applicable?).to be(true)
  end

  it "names an unloaded catalog the wishes alone name" do
    import = with(import_wish(create(:catalog_identity)))

    expect(import.unloaded_catalog_titles).to eq([ Catalog.title_for("mtg") ])
  end
end

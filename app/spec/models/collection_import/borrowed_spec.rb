require "rails_helper"

# Spec 142 Story 7: what reading and applying a file does about borrowed copies.
# rubocop:disable RSpec/DescribeClass, RSpec/MultipleMemoizedHelpers -- a behaviour of the reader and the apply, with a member, both their collections and two cards
RSpec.describe "An import and borrowed copies", type: :model do
  let(:member) { create(:user, name: "Sam Porter") }
  let(:own) { member.account }
  let(:shared) { member.membership.household.ensure_shared_account! }
  let(:card) { import_printing(name: "Sol Ring") }
  let(:other_card) { import_printing(name: "Serra Angel") }

  def borrowed(by = "Sam Porter", from = nil) = { "borrowed_by" => by, "from" => from }
  def row(entry = card, location: nil, **) = import_row(entry, location:, **)
  def file(lots, **) = import_file_v5(member, lots, **)
  def read(account, data) = CollectionImport.new(account:, user: member, file: StringIO.new(JSON.generate(data)))
  def modern(name, format = "modern") = { "name" => name, "collectible_type" => "mtg", "format" => format }

  # Applies +data+ as the page would; +forced+ keeps an upload that the preview would not have kept.
  def apply!(account, data, forced: false)
    upload = store_import!(account: account.reload, data:, user: member, forced:)
    apply_upload(account, upload)
  end

  def apply_upload(account, upload)
    CollectionImport::Apply.new(account: account.reload, user: member, fingerprint: upload.fingerprint, confirmed: true).call
  end

  # A borrow as it leaves the household: a loan of the member's, linked to a zone of theirs, with its lot.
  def lend(quantity = 1, **attributes)
    create(:loan, member:, **attributes).tap { create(:lot, account: shared, entry: card, location: it.location, quantity:) }
  end

  # Everything of the two collections an import could change.
  def state
    [ Lot.order(:id).pluck(:id, :account_id, :location_id, :quantity), Loan.order(:id).pluck(:id, :location_id, :borrower_id, :zone_id, :from_location_id),
      Location.order(:id).pluck(:id, :account_id, :kind, :name, :zone), Deck.order(:id).pluck(:location_id, :format) ]
  end

  describe "a file with a borrowed lot in a collection of one's own (AC-7.4)" do
    let(:message) { "This file has borrowed copies, which only a household collection can hold." }
    let(:data) { file([ row(location: borrowed) ]) }

    it "is refused when it is read, whatever its other rows" do
      import = read(own, file([ row, row(other_card, location: borrowed), row(other_card, location: borrowed("  ")) ]))

      expect([ import.refused?, import.refusal.reason ]).to eq([ true, message ])
    end

    it "is refused by an apply, which changes nothing and keeps no upload", :aggregate_failures do
      create(:lot, account: own, entry: card, quantity: 3)
      lend
      before = state
      upload = store_import!(account: own, data:, forced: true)

      result = apply_upload(own, upload)

      expect([ result.outcome, result.import.refusal.reason ]).to eq([ :refused, message ])
      expect(state).to eq(before)
      expect(ImportUpload.count).to eq(0)
    end

    it "judges a version 4 file as before: the object is a row's problem, not this refusal", :aggregate_failures do
      import = read(own, import_file_v4(member, [ row(location: borrowed) ]))

      expect(import.refused?).to be(false)
      expect(import.problem_rows.size).to eq(1)
    end

    it "judges a version 1 file as before, which applies and leaves loans as they were", :aggregate_failures do
      lend(2)
      loans = Loan.order(:id).pluck(:id, :zone_id, :borrower_id)

      result = apply!(own, import_file(member, [ import_row(card, quantity: 4) ]))

      expect(result.outcome).to eq(:applied)
      expect(Loan.order(:id).pluck(:id, :zone_id, :borrower_id)).to eq(loans)
      expect(shared.lots.borrowed.sum(:quantity)).to eq(2)
    end
  end

  describe "a household collection with borrowed copies (AC-7.5)" do
    let(:data) { file([ row(quantity: 7) ], profile: { "household_name" => "Number Nine" }) }

    def refusal(data) = read(shared, data).refusal&.reason

    it "refuses any file with the count, delimited", :aggregate_failures do
      lend(1)
      expect(refusal(data)).to eq("1 copy is borrowed. Mark it returned before applying a file.")

      lend(2)
      expect(refusal(data)).to eq("3 copies are borrowed. Mark them returned before applying a file.")
      expect(refusal(import_file(member, []))).to eq("3 copies are borrowed. Mark them returned before applying a file.")
      expect(refusal(import_file_v4(member, [ row ]))).to eq("3 copies are borrowed. Mark them returned before applying a file.")

      lend(998)
      expect(refusal(data)).to eq("1,001 copies are borrowed. Mark them returned before applying a file.")
    end

    it "counts the unlinked loans too, and not another household's" do
      create(:loan, member: create(:user)).then { create(:lot, account: it.account, entry: card, location: it.location) }
      create(:loan, :unlinked, account: shared, location: shared.locations.create!(kind: "loan", loan_name: "Ada"))
        .then { create(:lot, account: shared, entry: card, location: it.location, quantity: 2) }

      expect(refusal(data)).to eq("2 copies are borrowed. Mark them returned before applying a file.")
    end

    it "refuses an apply of a file previewed before the borrow, and changes nothing", :aggregate_failures do
      create(:lot, account: shared, entry: card, quantity: 3)
      upload = store_import!(account: shared, data:, user: member)
      lend(2)
      before = state

      result = apply_upload(shared, upload)

      expect([ result.outcome, result.import.refusal.reason ]).to eq([ :refused, "2 copies are borrowed. Mark them returned before applying a file." ])
      expect(state).to eq(before)
    end

    it "judges again inside the apply's write, for a borrow since the file was read" do
      import = read(shared, data)
      lend(2)

      import.replan

      expect(import.refusal&.reason).to eq("2 copies are borrowed. Mark them returned before applying a file.")
    end

    it "never counts a borrowed lot among the lots an apply would remove, whenever it was lent" do
      import = read(shared, data)
      lend(2)

      expect(import.plan.removed_lots).to eq([])
    end
  end

  # Decision 16's cap holds over every borrower and source, and a return relies on it, so a hand-made file may not break it.
  describe "a household file with more borrowed copies of one card than the cap (decision 16)" do
    let(:message) { "This file has more than 9,999 borrowed copies of one card in the same finish, condition and price paid." }

    def household_file(lots) = file(lots, locations: [ "Binder" ], profile: { "household_name" => "Number Nine" })

    it "is refused when two borrowers are together past it, each within it", :aggregate_failures do
      import = read(shared, household_file([ row(quantity: 5_000, location: borrowed("Sam")), row(quantity: 5_000, location: borrowed("Ada")) ]))

      expect([ import.refused?, import.refusal&.reason ]).to eq([ true, message ])
    end

    it "is refused when one borrower's two sources are together past it" do
      data = household_file([ row(quantity: 9_999, location: borrowed("Sam", "Binder")), row(location: borrowed("Sam")) ])

      expect(read(shared, data).refusal&.reason).to eq(message)
    end

    it "is refused by an apply, which writes nothing and keeps no upload", :aggregate_failures do
      data = household_file([ row(quantity: 9_999, location: borrowed("Sam")), row(location: borrowed("Ada")) ])
      upload = store_import!(account: shared, data:, user: member, forced: true)
      before = state

      result = apply_upload(shared, upload)

      expect([ result.outcome, result.import.refusal&.reason ]).to eq([ :refused, message ])
      expect(state).to eq(before)
      expect(ImportUpload.count).to eq(0)
    end

    it "applies at exactly the cap", :aggregate_failures do
      data = household_file([ row(quantity: 5_000, location: borrowed("Sam")), row(quantity: 4_999, location: borrowed("Ada")) ])

      expect(apply!(shared, data).outcome).to eq(:applied)
      expect(shared.lots.borrowed.sum(:quantity)).to eq(9_999)
    end

    it "counts each finish, condition, price and card apart, and no copy that isn't borrowed" do
      full = { quantity: 9_999, location: borrowed("Sam") }
      data = household_file([ row(**full), row(**full, finish: "foil"), row(**full, condition: "near_mint"), row(**full, price_paid: "1.00"),
        row(other_card, **full), row(quantity: 9_999, location: "Binder"), row(quantity: 9_999) ])

      expect(read(shared, data).refused?).to be(false)
    end
  end

  describe "a household's file applied to an empty household collection (AC-7.3)" do
    let(:data) do
      file([ row(location: "Binder", quantity: 5), row(location: borrowed("Sam", "BINDER"), quantity: 2), row(other_card, location: borrowed("sam", "Binder")),
             row(card, location: borrowed("Sam"), finish: "foil"), row(other_card, location: borrowed("Sam", "Binder"), finish: "foil") ],
        locations: [ "Binder" ], profile: { "household_name" => "Number Nine" })
    end

    def loans = shared.loans.includes(:location, :from_location).map { [ it.location.name, it.from_location&.name, it.borrower_id, it.zone_id ] }

    it "makes one unlinked loan for each name as written and source", :aggregate_failures do
      expect(apply!(shared, data).outcome).to eq(:applied)

      expect(loans).to contain_exactly([ "Sam", "Binder", nil, nil ], [ "sam", "Binder", nil, nil ], [ "Sam", nil, nil, nil ])
      expect(shared.locations.loans.count).to eq(3)
    end

    it "holds the copies there, borrowed by that name and not free", :aggregate_failures do
      apply!(shared, data)

      lots = shared.lots.includes(:location, :entry).map { [ it.entry.name, it.finish, it.place_label, it.quantity ] }
      expect(lots).to contain_exactly([ "Sol Ring", nil, "Binder", 5 ], [ "Sol Ring", nil, "Borrowed by Sam", 2 ], [ "Serra Angel", nil, "Borrowed by sam", 1 ],
        [ "Sol Ring", "foil", "Borrowed by Sam", 1 ], [ "Serra Angel", "foil", "Borrowed by Sam", 1 ])
      expect(shared.lots.free.sum(:quantity)).to eq(5)
      expect(shared.lots.borrowed.sum(:quantity)).to eq(5)
      expect(shared.lots.borrowed.map { it.lot_key == Lot.key_for(it.finish, it.condition, it.price_paid_cents, it.location_id) }).to all(be(true))
    end

    it "exports as the same collection", :aggregate_failures do
      apply!(shared, data)

      exported = JSON.parse(CollectionExport.new(account: shared.reload, at: Time.utc(2026, 12, 25)).to_json)
      expected = data.merge("profile" => exported["profile"], "lots" => data["lots"].map { |lot| lot["location"].is_a?(Hash) ? lot.merge("location" => lot["location"].merge("from" => lot["location"]["from"] && "Binder")) : lot })

      expect(ExportFormatRules.same_collection?(expected, exported)).to be(true)
    end

    it "writes the loans and their locations in one statement each, however many", :aggregate_failures do
      lots = Array.new(20) { |index| row(location: borrowed("Member #{index}")) }
      statements = []
      counter = ->(*, payload) { statements << payload[:sql][/\AINSERT INTO "?(\w+)/, 1] }

      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { apply!(shared, file(lots)) }

      expect(statements.tally.slice("locations", "loans")).to eq("locations" => 1, "loans" => 1)
      expect(shared.loans.count).to eq(20)
    end

    it "shows a borrowed row with a problem by its borrower, and an unlisted source by name", :aggregate_failures do
      import = read(shared, file([ row(location: borrowed("Sam", "Long box")) ]))
      problem = import.problem_rows.sole

      expect(problem.problems.map(&:reason)).to eq([ "Its source “Long box” isn't one of the file's locations." ])
      expect(problem.problems.map(&:summary)).to eq([ "Its source isn't one of the file's locations." ])
      expect(problem.described).to include(borrowed: "Borrowed by Sam", location: nil)
    end
  end

  describe "an own apply that would remove a deck or zone holding borrowed copies (AC-7.6)" do
    let(:deck) { create(:deck, account: own, name: "Izzet Tempo") }

    before { create(:lot, account: own, entry: card, quantity: 3) }

    def expect_refused(data)
      before = state

      result = apply!(own, data)

      expect([ result.outcome, result.import.refusal&.reason ])
        .to eq([ :refused, "The deck “Izzet Tempo” holds borrowed copies. Return them to the household before applying this file." ])
      expect(state).to eq(before)
    end

    it "is refused for a removed deck, after a preview that did not refuse it", :aggregate_failures do
      lend(2, zone: deck.zone("main"))
      data = file([ row(quantity: 9) ])

      expect(read(own, data).refused?).to be(false)
      expect_refused(data)
    end

    it "is refused for a zone a format change drops", :aggregate_failures do
      lend(2, zone: deck.zone("sideboard"))

      expect_refused(file([ row(quantity: 9) ], decks: [ modern("Izzet Tempo", "commander") ]))
    end

    it "applies any other file and leaves loans as they were", :aggregate_failures do
      loan = lend(2, zone: deck.zone("main"))
      create(:deck, account: own, name: "Lent nothing")
      before = loan.attributes

      result = apply!(own, file([ row(quantity: 9) ], decks: [ modern("IZZET TEMPO", "commander") ]))

      expect(result.outcome).to eq(:applied)
      expect(loan.reload.attributes).to eq(before)
      expect(shared.lots.borrowed.sum(:quantity)).to eq(2)
      expect(own.decks.count).to eq(1)
    end

    it "applies a version 3 file, which leaves decks and so their loans", :aggregate_failures do
      loan = lend(2, zone: deck.zone("main"))

      result = apply!(own, import_file_v3(member, [ row(quantity: 9) ]))

      expect(result.outcome).to eq(:applied)
      expect(loan.reload.zone_id).to eq(deck.zone("main").id)
    end
  end
end
# rubocop:enable RSpec/DescribeClass, RSpec/MultipleMemoizedHelpers

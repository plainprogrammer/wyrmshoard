require "rails_helper"

# Spec 116 Story 3: applying a version 5 file puts the wish list back, in the apply's one transaction.
RSpec.describe CollectionImport::Apply, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }

  def preview!(wishes, lots: [], for_user: user) = store_import!(account: for_user.account.reload, data: import_file_v5(for_user, lots, wishes:))

  def apply(upload, confirmed: true, for_account: account)
    described_class.new(account: for_account.reload, fingerprint: upload.fingerprint, confirmed:).call
  end

  def card(name = "Serra Angel") = create(:catalog_identity, name:)

  # Every column of every wish, `updated_at` among them.
  def rows = account.wishes.reload.order(:id).map(&:attributes)

  def listed = account.wishes.reload.map { |wish| [ wish.catalog_identity_id, wish.catalog_entry_id, wish.finish, wish.quantity, wish.note ] }

  def prices = account.wishes.reload.order(:id).pluck(:max_price_cents)

  it "makes the list hold exactly the file's wishes", :aggregate_failures do
    entry = import_printing
    changed, kept, gone = card("Shock"), card("Opt"), card("Duress")
    create(:wish, account:, identity: changed)
    held_wish(account, identity: kept, note: "kept")
    create(:wish, account:, identity: gone)
    elsewhere = create(:wish, identity: gone)
    upload = preview!([ import_wish(changed, quantity: 3, note: "why? 'more'"), import_wish(kept, note: "kept"), import_wish(entry, finish: "foil", quantity: 2) ])

    expect(apply(upload).outcome).to eq(:applied)
    expect(listed).to contain_exactly([ changed.id, nil, nil, 3, "why? 'more'" ], [ kept.id, nil, nil, 1, "kept" ],
      [ entry.catalog_identity_id, entry.id, "foil", 2, nil ])
    expect(Wish.exists?(elsewhere.id)).to be(true)
  end

  it "keeps a changed wish's id, for a printing wish and an any-printing one, and doesn't write an unchanged one", :aggregate_failures do
    entry = import_printing
    printing = held_wish(account, entry:, finish: "foil")
    any = held_wish(account, identity: card)
    unchanged = held_wish(account, identity: card("Opt"))
    before = unchanged.reload.attributes

    later = "2026-11-02T03:04:05Z"

    apply(preview!([ import_wish(entry, finish: "foil", quantity: 4, changed_at: later), import_wish(any.identity, added_at: later),
      import_wish(unchanged.identity) ]))

    expect(account.wishes.order(:id).pluck(:id)).to eq([ printing.id, any.id, unchanged.id ])
    expect([ printing.reload.quantity, printing.created_at, printing.updated_at ])
      .to eq([ 4, Time.utc(2026, 10, 1, 10), Time.utc(2026, 11, 2, 3, 4, 5) ])
    expect([ any.reload.created_at, any.updated_at ]).to all(eq(Time.utc(2026, 11, 2, 3, 4, 5)))
    expect(unchanged.reload.attributes).to eq(before)
  end

  it "sets a price on an added wish, and changes and clears it on a held one", :aggregate_failures do
    entry = import_printing
    raised = create(:wish, account:, entry:, max_price_cents: 100)
    cleared = create(:wish, account:, identity: card, max_price_cents: 200)

    apply(preview!([ import_wish(entry, max_price: "99999999.99"), import_wish(cleared.identity), import_wish(card("Opt"), max_price: "0.05") ]))

    expect(prices).to eq([ Wish::MAX_PRICE_CENTS, nil, 5 ])
    expect(account.wishes.order(:id).pluck(:id).first(2)).to eq([ raised.id, cleared.id ])
  end

  it "previews an applied export as nothing to change" do
    source = create(:user)
    entry = import_printing
    create(:wish, account: source.account, entry:, finish: "foil", note: "a note", max_price_cents: 1_250)
    create(:wish, account: source.account, identity: entry.identity, quantity: 2)
    data = JSON.parse(CollectionExport.new(account: source.account, at: Time.utc(2026, 12, 24, 12)).to_json)

    apply(store_import!(account:, data:))

    expect(CollectionImport.new(account: account.reload, file: import_io(data)).plan.nothing_to_change?).to be(true)
  end

  it "writes nothing for an unconfirmed apply that removes wishes", :aggregate_failures do
    create(:wish, account:, identity: card)
    upload = preview!([])
    before = rows

    expect(apply(upload, confirmed: false).outcome).to eq(:unconfirmed)
    expect(rows).to eq(before)
  end

  it "leaves every wish for a version 4 file, updated_at included, and isn't stale for a wish edited since the preview", :aggregate_failures do
    held = create(:wish, account:, identity: card, updated_at: 1.day.ago)
    upload = store_import!(account:, data: import_file_v4(user, [ import_row(import_printing, location: nil) ]))
    held.update!(quantity: 5)
    create(:wish, account:, identity: card("Opt"), updated_at: 1.day.ago)
    before = rows

    expect(apply(upload).outcome).to eq(:applied)
    expect([ account.lots.count, rows ]).to eq([ 1, before ])
  end

  {
    "a wish it would change has only its note edited" => -> { account.wishes.order(:id).first.update!(note: "new") },
    "a wish it would remove is edited" => -> { account.wishes.order(:id).last.update!(note: "new") },
    "a wish is added" => -> { create(:wish, account:, identity: card("Opt")) },
    "a wish it would remove is removed" => -> { account.wishes.order(:id).last.destroy! }
  }.each do |name, change|
    it "is stale when #{name} before the apply", :aggregate_failures do
      held = held_wish(account, identity: card)
      held_wish(account, identity: card("Shock"))
      upload = preview!([ import_wish(held.identity, quantity: 2) ])
      instance_exec(&change)
      before = rows

      expect(apply(upload).outcome).to eq(:stale)
      expect(rows).to eq(before)
    end
  end

  # The lists that point at lots, among them the two that point at wishes too: the number-entry list and Got it's Undo.
  def working_state_for(lot)
    NumberEntry.create!(account:).lines.create!(account:, entry: lot.entry, lot:, quantity: 1, finish: nil, line_key: SecureRandom.hex(16))
    Scanner::Sitting.create!(account:).entries.create!(account:, printing: lot.entry, lot:, finish: nil, reading_key: SecureRandom.hex(16))
    session = user.sessions.create!
    BulkSelection.for(session).marks.create!(account:, lot:)
    BulkRemoval.create!(session:, account:, copies: 1, lots_data: [ { "catalog_entry_id" => lot.catalog_entry_id, "quantity" => 1 } ])
    got_it(session, lot:)
  end

  # A Got it that can still be undone.
  def got_it(session = user.sessions.create!, **attributes)
    Wish::Acquisition.create!(session:, account:, quantity: 1, wish_data: { "note" => "kept" }, **attributes)
  end

  it "ends the Got it Undo for an applied change of wishes", :aggregate_failures do
    removed = create(:wish, account:, identity: card)
    acquisition = got_it(wish: removed)

    expect(apply(preview!([])).outcome).to eq(:applied)
    expect(acquisition.reload).not_to be_usable
  end

  it "ends the number-entry list and Got it's Undo, and nothing else, for a change of wishes alone", :aggregate_failures do
    entry = import_printing
    working_state_for(held_lot(account, entry, quantity: 1))

    expect(apply(preview!([ import_wish(entry) ], lots: [ import_row(entry, location: nil) ])).outcome).to eq(:applied)
    expect([ NumberEntry.count, NumberEntry::Line.count, Wish::Acquisition.usable.count ]).to eq([ 0, 0, 0 ])
    expect([ Scanner::Sitting.count, BulkSelection::Mark.count ]).to eq([ 1, 1 ])
    expect(BulkRemoval.sole.lots_data).to be_present
  end

  # A wish line of number entry (spec 118) refers to its wish, which the file may remove.
  it "removes a wish a number-entry wish line refers to, ending the list", :aggregate_failures do
    entry = import_printing
    NumberEntry.add!(account:, entry:, quantity: 1, finish: nil, line_key: SecureRandom.hex(16), destination: "wishlist")

    expect(apply(preview!([])).outcome).to eq(:applied)
    expect([ account.wishes.count, NumberEntry.count, NumberEntry::Line.count ]).to eq([ 0, 0, 0 ])
  end

  # Both steps end the number-entry list then: the wishes' first, and the lots' after it.
  it "ends every list for a change of lots and wishes together", :aggregate_failures do
    entry = import_printing
    working_state_for(held_lot(account, entry, quantity: 1))

    expect(apply(preview!([ import_wish(entry) ], lots: [ import_row(entry, quantity: 2, location: nil) ])).outcome).to eq(:applied)
    expect([ NumberEntry.count, NumberEntry::Line.count, Scanner::Sitting.count, BulkSelection::Mark.count, Wish::Acquisition.usable.count ]).to eq([ 0, 0, 0, 0, 0 ])
    expect(account.wishes.count).to eq(1)
  end

  it "rolls back lots and wishes when a later write fails", :aggregate_failures do
    entry = import_printing
    create(:wish, account:, identity: card)
    upload = preview!([ import_wish(entry) ], lots: [ import_row(entry, location: nil) ])
    allow(CollectionImport::WorkingState).to receive(:clear!).and_raise(RuntimeError, "disk full")
    before = rows

    expect { apply(upload) }.to raise_error(RuntimeError, "disk full")
    expect([ account.lots.count, rows ]).to eq([ 0, before ])
  end

  it "gives a printing wish this instance's card, added or changed", :aggregate_failures do
    entry, moved = import_printing, import_printing
    stale = card("Old card")
    create(:wish, account:, entry: moved).update_columns(catalog_identity_id: stale.id)
    named = ->(wish) { wish.merge("identity" => import_wish(stale)["identity"]) }

    apply(preview!([ named.(import_wish(entry)), named.(import_wish(moved, quantity: 2)) ]))

    expect(account.wishes.pluck(:catalog_entry_id, :catalog_identity_id))
      .to contain_exactly([ entry.id, entry.catalog_identity_id ], [ moved.id, moved.catalog_identity_id ])
  end

  it "writes nothing when the catalog no longer has a wish's card between preview and apply", :aggregate_failures do
    identity = card
    create(:wish, account:, identity: card("Shock"))
    upload = preview!([ import_wish(identity) ])
    identity.update!(external_key: "replaced")
    before = rows

    expect(apply(upload).outcome).to eq(:refused)
    expect([ rows, ImportUpload.count ]).to eq([ before, 0 ])
  end

  it "writes rows the Wish model accepts", :aggregate_failures do
    entry = import_printing

    apply(preview!([ import_wish(entry, finish: "foil", quantity: 9_999, note: "x" * 200), import_wish(entry), import_wish(entry.identity) ]))

    expect(account.wishes.count).to eq(3)
    expect(account.wishes).to all(be_valid)
  end

  # The statements of applying +count+ wishes, half of each kind, to an account of its own.
  def statements_for(count)
    other = create(:user)
    wishes = Array.new(count) { |index| index.even? ? import_wish(import_printing) : import_wish(card) }
    upload = preview!(wishes, for_user: other)
    count_queries { apply(upload, for_account: other.account) }
  end

  it "writes in batches, never one statement per wish" do
    expect(statements_for(30)).to eq(statements_for(3))
  end

  def inserts_into_wishes
    sql = []
    counter = ->(*, payload) { sql << payload[:sql] if payload[:sql].start_with?("INSERT INTO wishes ") }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    sql.size
  end

  it "upserts each kind of wish in slices of the batch size", :aggregate_failures do
    stub_const("CollectionImport::BATCH_SIZE", 2)
    upload = preview!(Array.new(5) { import_wish(import_printing) } + [ import_wish(card) ])

    expect(inserts_into_wishes { apply(upload) }).to eq(4)
    expect(account.wishes.count).to eq(6)
  end
end

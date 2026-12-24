require "rails_helper"

# Spec 116 FR-3, FR-4: what applying a version 5 file would do with the wish list.
RSpec.describe CollectionImport::Wishes, type: :model do
  let(:user) { create(:user) }
  let(:account) { user.account }

  def import(wishes) = CollectionImport.new(account: account.reload, file: import_io(import_file_v5(user, [], wishes:)))
  def compared(wishes) = import(wishes).wishes
  def fingerprint(wishes) = import(wishes).plan.fingerprint("sum")
  def card(name = "Serra Angel") = create(:catalog_identity, name:)

  # A note the model's normalization would not store as given.
  def store_note(wish, note) = Wish.lease_connection.exec_update("UPDATE wishes SET note = ? WHERE id = ?", "SQL", [ note, wish.id ])

  def wish_statements
    sql = []
    counter = ->(*, payload) { sql << payload[:sql] if payload[:sql].match?(/\bFROM "wishes"/) && !payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    sql
  end

  it "counts added, changed, unchanged and removed by wish identity", :aggregate_failures do
    printing = import_printing
    other = card("Shock")
    kept = import_printing
    any = held_wish(account, identity: printing.identity)
    edited = held_wish(account, identity: other, quantity: 2)
    held_wish(account, entry: kept, finish: "foil")

    # The printing wish and the held any-printing wish name one card and no finish, and are not one wish.
    wishes = compared([ import_wish(printing), import_wish(other, quantity: 3), import_wish(kept, finish: "foil") ])

    expect(wishes.counts).to eq(added: 1, changed: 1, unchanged: 1, removed: 1)
    expect([ wishes.counted?, wishes.added.map(&:number), wishes.changed.map(&:number) ]).to eq([ true, [ 1 ], [ 2 ] ])
    expect(wishes.held_for(wishes.changed.first).id).to eq(edited.id)
    expect(wishes.quantity_to_write(wishes.changed.first)).to eq(3)
    expect(wishes.removed.map(&:id)).to eq([ any.id ])
    expect(wishes.removed.first.described).to eq(set_code: nil, collector_number: nil, language: nil, finish: nil, any_finish: true, any_printing: true)
  end

  it "counts a change of quantity or note", :aggregate_failures do
    cards = Array.new(4) { |index| card("Card #{index}") }
    held_wish(account, identity: cards[0])
    held_wish(account, identity: cards[1], note: "old")
    held_wish(account, identity: cards[2], note: "dropped")
    held_wish(account, identity: cards[3], note: "kept", quantity: 2)

    wishes = compared([ import_wish(cards[0], quantity: 2), import_wish(cards[1], note: "new"), import_wish(cards[2]),
      import_wish(cards[3], note: "kept", quantity: 2) ])

    expect(wishes.changed.map(&:number)).to eq([ 1, 2, 3 ])
    expect(wishes.counts).to eq(added: 0, changed: 3, unchanged: 1, removed: 0)
  end

  it "counts a changed price", :aggregate_failures do
    cards = Array.new(4) { |index| card("Card #{index}") }
    held_wish(account, identity: cards[0])
    held_wish(account, identity: cards[1], max_price_cents: 150)
    held_wish(account, identity: cards[2], max_price_cents: 0)
    held_wish(account, identity: cards[3], max_price_cents: 5)

    wishes = compared([ import_wish(cards[0], max_price: "1.00"), import_wish(cards[1], max_price: "1.51"), import_wish(cards[2]),
      import_wish(cards[3], max_price: "0.05") ])

    expect(wishes.changed.map(&:number)).to eq([ 1, 2, 3 ])
    expect(wishes.counts).to eq(added: 0, changed: 3, unchanged: 1, removed: 0)
  end

  it "counts a time-only difference as changed, and a sub-second held time as unchanged", :aggregate_failures do
    cards = Array.new(3) { |index| card("Card #{index}") }
    held_wish(account, identity: cards[0])
    held_wish(account, identity: cards[1])
    held = held_wish(account, identity: cards[2])
    held.update_columns(created_at: held.created_at + 0.9, updated_at: held.updated_at + 0.9)

    wishes = compared([ import_wish(cards[0], added_at: "2026-10-01T09:59:59Z", changed_at: "2026-10-01T10:00:00Z"),
      import_wish(cards[1], changed_at: "2026-10-01T10:00:01Z"), import_wish(cards[2]) ])

    expect(wishes.changed.map(&:number)).to eq([ 1, 2 ])
    expect(wishes.counts).to eq(added: 0, changed: 2, unchanged: 1, removed: 0)
  end

  it "counts no change for an equal wish, a stored note holding U+0000 or only U+2028 included", :aggregate_failures do
    cards = Array.new(3) { |index| card("Card #{index}") }
    held = cards.map { |identity| held_wish(account, identity:) }
    [ "a\u0000b", "\u0000", "\u2028" ].zip(held).each { |note, wish| store_note(wish, note) }

    wishes = compared([ import_wish(cards[0], note: "ab"), import_wish(cards[1]), import_wish(cards[2]) ])

    expect(wishes.counts).to eq(added: 0, changed: 0, unchanged: 3, removed: 0)
    expect(wishes.nothing_to_change?).to be(true)
  end

  it "counts a held wish that only a problem row names as removed", :aggregate_failures do
    identity = card
    held = held_wish(account, identity:)

    wishes = compared([ import_wish(identity, quantity: 10_000) ])

    expect(wishes.counts).to eq(added: 0, changed: 0, unchanged: 0, removed: 1)
    expect(wishes.removed.map(&:id)).to eq([ held.id ])
  end

  # Held wishes in the order the removed list gives them: by name, any printing first, then set, number, language and finish.
  # The last is made first of the list by its localized name.
  def held_in_order
    aaa, bbb = %w[aaa bbb].map { |code| create(:catalog_set, code:) }
    printing = ->(set, number, language = "en") { import_printing(name: "Alpha", set:, number:, language:) }
    two = printing.(aaa, "2")
    targets = [ [ card("Alpha") ], [ card("Alpha"), "foil" ], [ printing.(aaa, "2", "de") ], [ two ], [ two, "foil" ], [ printing.(aaa, "10") ],
      [ printing.(aaa, "★") ], [ printing.(bbb, "1") ], [ card("Beta") ] ]
    targets.unshift([ import_printing(name: "Zulu", language: "de", localized_name: "Aardvark") ])
    targets.map { |target, finish| held_wish(account, finish:, **(target.is_a?(Catalog::Entry) ? { entry: target } : { identity: target })) }
  end

  it "lists removed wishes by name, any printing first, then set, number, language and finish", :aggregate_failures do
    expected = held_in_order

    removed = compared([]).removed

    expect(removed.map(&:id)).to eq(expected.map(&:id))
    expect([ removed.first.name, removed.second.name ]).to eq([ "Aardvark", "Alpha" ])
    expect(removed[5].described).to eq(set_code: "aaa", collector_number: "2", language: "en", finish: "foil", any_finish: false, any_printing: false)
  end

  it "lists the first 100 removed wishes and counts the rest", :aggregate_failures do
    101.times { |index| held_wish(account, identity: card("Card #{index.to_s.rjust(3, "0")}")) }

    wishes = compared([])

    expect([ wishes.listed_removed.size, wishes.more_removed, wishes.removed.size ]).to eq([ 100, 1, 101 ])
    expect(wishes.listed_removed.last.name).to eq("Card 099")
  end

  it "reads the held wishes in one statement, the account's own only", :aggregate_failures do
    create(:wish, identity: card("Another account's"))
    3.times { held_wish(account, identity: card) }
    held_wish(account, entry: import_printing)
    subject = import([])

    expect(wish_statements { subject.wishes }.size).to eq(1)
    expect(subject.wishes.removed.size).to eq(4)
  end

  it "counts nothing for a version 4 file, whose fingerprint is what it was", :aggregate_failures do
    held_wish(account, identity: card)
    read = CollectionImport.new(account:, file: import_io(import_file_v4(user, [])))
    plan = nil

    expect(wish_statements { plan = read.plan }).to eq([])
    expect([ plan.wishes.counted?, plan.wishes.counts.values.sum, plan.writes_wishes?, plan.nothing_to_change?, plan.removes? ])
      .to eq([ false, 0, false, true, false ])
    parts = [ "sum", [], [], [], nil, plan.locations.fingerprint_part, plan.decks.fingerprint_part, plan.proxies.fingerprint_part ]
    expect(plan.fingerprint("sum")).to eq(Digest::SHA256.hexdigest(JSON.generate(parts)))
  end

  it "puts the wishes after the proxies and before the currency in the fingerprint", :aggregate_failures do
    identity = card
    changed = held_wish(account, identity:)
    removed = held_wish(account, identity: card("Shock"))
    added = card("Opt")
    plan = import([ import_wish(identity, quantity: 2), import_wish(added) ]).plan
    part = [ [ 2 ], [ [ 1, changed.id, changed.updated_at.getutc.iso8601(6) ] ], [ [ removed.id, removed.updated_at.getutc.iso8601(6) ] ] ]

    expect(plan.wishes.fingerprint_part).to eq(part)
    parts = [ "sum", [], [], [], nil, plan.locations.fingerprint_part, plan.decks.fingerprint_part, plan.proxies.fingerprint_part, part ]
    expect(plan.fingerprint("sum")).to eq(Digest::SHA256.hexdigest(JSON.generate(parts)))
  end

  it "changes the fingerprint when a held wish it would change or remove is edited, added or removed", :aggregate_failures do
    identity = card
    changed = held_wish(account, identity:)
    removed = held_wish(account, identity: card("Shock"))
    file = [ import_wish(identity, quantity: 2) ]
    seen = [ fingerprint(file) ]

    expect(fingerprint(file)).to eq(seen.first)
    changed.update!(note: "a note alone")
    seen << fingerprint(file)
    removed.update!(note: "a note alone")
    seen << fingerprint(file)
    held_wish(account, identity: card("Opt"))
    seen << fingerprint(file)
    removed.destroy!
    seen << fingerprint(file)

    expect(seen.uniq).to eq(seen)
  end

  it "has nothing to change, and removes, by the wishes too", :aggregate_failures do
    identity = card
    state = ->(wishes) { import(wishes).plan.then { [ it.nothing_to_change?, it.removes?, it.writes_wishes?, it.writes_lots? ] } }

    expect(state.([])).to eq([ true, false, false, false ])
    expect(state.([ import_wish(identity) ])).to eq([ false, false, true, false ])
    held_wish(account, identity:)
    expect(state.([ import_wish(identity) ])).to eq([ true, false, false, false ])
    expect(state.([ import_wish(identity, quantity: 2) ])).to eq([ false, false, true, false ])
    expect(state.([])).to eq([ false, true, true, false ])
  end

  it "reads the held wishes again when the plan is made again", :aggregate_failures do
    identity = card
    read = import([ import_wish(identity) ])
    expect(read.plan.wishes.counts).to include(added: 1, unchanged: 0)

    held_wish(account, identity:)

    expect(read.replan.wishes.counts).to include(added: 0, unchanged: 1)
  end
end

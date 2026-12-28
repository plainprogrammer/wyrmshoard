require "rails_helper"

# Spec 174 decision 6, AC-5.1, AC-6.3: a household's stored count after each request that writes its collection.
RSpec.describe "A household's stored count", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:set) { create(:catalog_set, code: "mh3") }

  before { sign_in_as(user) }

  def printing(number)
    entry = create(:catalog_entry, set:, number:, identity: create(:catalog_identity, name: "Card #{number}"), name: "Card #{number}")
    create(:mtg_printing, entry:, finishes: %w[nonfoil foil])
    entry
  end

  def stored = Household.where(id: account.household_id).pick(:entry_count)

  # The request was answered without an error and left the stored count equal to what the household holds, +count+.
  def expect_count(count)
    expect(response.status).to be < 400
    expect([ stored, Household::EntryCount.live(account.household_id) ]).to eq([ count, count ])
  end

  def add_copy(entry)
    post catalog_entry_lots_path(entry), params: { lot: { quantity: "1", finish: "nonfoil", condition: "", price_paid: "", location_id: "" } }
  end

  def quick_add(entry) = post(catalog_entry_quick_add_path(entry))

  def enter_number(number)
    post collection_number_entry_lines_path,
      params: { type: "mtg", set: "mh3", language: "en", line: { number:, quantity: "1", line_key: SecureRandom.hex(16) } }
  end

  def remove_in_bulk(lot)
    post collection_selection_path, params: { q: "" }
    patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0", shown_ids: [ lot.id ], ticked_ids: [ lot.id ] }
    post collection_bulk_removals_path
  end

  def apply_import(rows)
    store_import!(account:, data: import_file(user, rows))
    post collection_import_path, params: { fingerprint: account.reload.import_upload.fingerprint, confirm_removal: "1" }
  end

  context "when hosted", :hosted do
    it "stores the count that the database holds after every way of adding and removing", :aggregate_failures do
      first, second, third, fourth = %w[1 2 3 4].map { printing(it) }

      add_copy(first)
      expect_count(1)
      quick_add(second)
      expect_count(2)
      enter_number("3")
      expect_count(3)
      delete lot_path(account.lots.find_by!(entry: first))
      expect_count(2)
      remove_in_bulk(account.lots.find_by!(entry: second))
      expect_count(1)
      post collection_bulk_removal_undo_path(BulkRemoval.undoable.sole)
      expect_count(2)
      apply_import([ import_row(third), import_row(fourth), import_row(first) ])
      expect_count(3)
    end

    # A join or a departure that commits between the request loading its session and its add: the account is in another
    # household by the time the count is brought up to date.
    it "counts the household the account is in once the write is done", :aggregate_failures do
      entry = printing("1")
      elsewhere = Household.create!(name: "Elsewhere")
      moved = false
      move = lambda do |*, payload|
        next if moved || !payload[:sql].start_with?('INSERT INTO "lots"')

        moved = true
        Account.where(id: account.id).update_all(household_id: elsewhere.id)
      end

      ActiveSupport::Notifications.subscribed(move, "sql.active_record") { quick_add(entry) }

      expect([ moved, response.status, Household.where(id: elsewhere.id).pick(:entry_count) ]).to eq([ true, 303, 1 ])
    end

    it "forgets the count of an unlimited household after its write", :aggregate_failures do
      Household.where(id: account.household_id).update_all(plan_key: "family", entry_count: 9)

      quick_add(printing("1"))

      expect([ response.status, stored ]).to eq([ 303, nil ])
    end

    it "keeps the added copy and answers as usual when the count can't be written", :aggregate_failures do
      allow(Household::EntryCount).to receive(:write).and_raise(ActiveRecord::StatementTimeout)
      allow(Rails.logger).to receive(:warn)

      quick_add(printing("1"))

      expect([ response.status, account.lots.count, stored ]).to eq([ 303, 1, nil ])
      expect(Rails.logger).to have_received(:warn).with(/entry count/)
    end

    # A count is already stored, so the page's banner has nothing to count and store (spec 174 decision 6).
    it "writes no count for a request that writes nothing of a collection", :aggregate_failures do
      Household.where(id: account.household_id).update_all(entry_count: 9)

      expect(write_statements_to("households") { get collection_path }).to be_empty
      expect(stored).to eq(9)
    end
  end

  context "with hosted mode off", hosted: false do
    it "stores no count and asks nothing about one", :aggregate_failures do
      statements = []
      recorder = ->(*, payload) { statements << payload[:sql] if payload[:sql].include?("entry_count") }

      ActiveSupport::Notifications.subscribed(recorder, "sql.active_record") { quick_add(printing("1")) }

      expect([ response.status, stored ]).to eq([ 303, nil ])
      expect(statements).to be_empty
    end
  end
end

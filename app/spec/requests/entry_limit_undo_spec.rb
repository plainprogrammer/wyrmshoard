require "rails_helper"

# Spec 174 decision 9, AC-3.6 to AC-3.9: an Undo of a bulk removal is not an addition. It is refused only when what it
# restores would leave the household past both twice its ceiling and what it held just before that removal.
RSpec.describe "A plan's printing limit and the Undo of a bulk removal", :hosted, type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }

  before { sign_in_as(user) }

  def html = Nokogiri::HTML5(response.body)

  def alerts = html.css(".c-status__message--alert").map { it.text.squish }

  def printings_held = Household::EntryCount.live(account.household_id)

  def lots = account.lots.order(:id).map { it.slice(:catalog_entry_id, :finish, :quantity) }

  # Removes every lot in bulk mode, or every lot but +keeping+, and returns the removal's record.
  def remove_in_bulk(keeping: [])
    kept = account.lots.where(catalog_entry_id: keeping).ids
    post collection_selection_path, params: { q: "" }
    patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0", all: "1", shown_ids: kept, baseline_ids: kept }
    post collection_bulk_removals_path
    BulkRemoval.undoable.sole
  end

  def undo(removal) = post(collection_bulk_removal_undo_path(removal))

  def expect_restored(count)
    expect(response).to have_http_status(:see_other)
    expect([ printings_held, BulkRemoval.undoable.count ]).to eq([ count, 0 ])
  end

  def expect_refused(count, removal)
    expect([ response.status, alerts ]).to eq([ 422, [ "Nothing restored. You would have #{count} different printings, and the " \
      "Free plan takes no new one past 550." ] ])
    expect(removal.reload).to be_undoable
  end

  it "restores every lot when the household was within its ceiling, whatever was added since", :aggregate_failures do # AC-3.6
    fill_printings(account, 550)
    removal = remove_in_bulk
    fill_printings(account, 550)

    undo(removal)

    expect_restored(1_100)
  end

  it "refuses at 1,101 with 422, the sentence and nothing changed, and keeps the record", :aggregate_failures do # AC-3.8
    fill_printings(account, 601)
    removal = remove_in_bulk
    fill_printings(account, 500)
    before = lots
    kept = removal.lots_data

    undo(removal)

    expect_refused("1,101", removal)
    expect([ lots, removal.lots_data ]).to eq([ before, kept ])
  end

  it "restores a household that held 3,000, and refuses 3,001", :aggregate_failures do # AC-3.9
    held = fill_printings(account, 3_000)
    removal = remove_in_bulk(keeping: held.first(100))
    expect([ printings_held, removal.entries_before ]).to eq([ 100, 3_000 ])

    added = fill_printings(account, 1)
    undo(removal)
    expect_refused("3,001", removal)

    account.lots.where(catalog_entry_id: added).delete_all
    undo(removal)
    expect_restored(3_000)
  end

  it "counts what another account of the household holds", :aggregate_failures do
    member = join_household(create(:user, name: "Sam"), of: user)
    Household.where(id: account.household_id).update_all(plan_key: "free")
    fill_printings(account, 601)
    post collection_selection_path, params: { q: "", **drawn_for_own }
    patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0", all: "1", **drawn_for_own }
    post collection_bulk_removals_path, params: drawn_for_own
    removal = BulkRemoval.undoable.sole
    fill_printings(member.account, 500)

    post collection_bulk_removal_undo_path(removal), params: drawn_for_own

    expect([ response.status, alerts ]).to eq([ 422, [ "Nothing restored. The household would have 1,101 different printings, " \
      "and the Free plan takes no new one past 550." ] ])
  end

  it "records the count before the removal on any plan", :aggregate_failures do
    Household.where(id: account.household_id).update_all(plan_key: "family")
    fill_printings(account, 3)

    expect(remove_in_bulk.entries_before).to eq(3)
  end

  it "guards no Undo whose record has no count", :aggregate_failures do
    fill_printings(account, 601)
    removal = remove_in_bulk
    removal.update_columns(entries_before: nil)
    fill_printings(account, 600)

    undo(removal)

    expect_restored(1_201)
  end

  it "records no count with hosted mode off", :aggregate_failures, hosted: false do
    fill_printings(account, 3)

    removal = remove_in_bulk
    expect(removal.entries_before).to be_nil

    undo(removal)
    expect_restored(3)
  end
end

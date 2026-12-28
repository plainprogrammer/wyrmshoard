require "rails_helper"

# Spec 174, Performance: the statements a page and a write gain over the same request with hosted mode off, at most, on a
# limited household and on one with no printing limit; and with hosted mode off none names `households` (AC-6.3).
RSpec.describe "The queries a plan's printing limit adds", type: :request do
  include CollectionPagesHelpers

  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:held) { import_printing(name: "Held Card") }
  let(:fresh) { import_printing(name: "New Card") }

  before do
    [ held, fresh ].each { it.set.code } # made before anything is measured
    sign_in_as(user)
    get collection_path # the session's first request does what only a first one does
  end

  def statements(&)
    recorder = StatementRecorder.new
    ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS, &)
    recorder.statements.map(&:sql)
  end

  def mode(hosted) = allow(Hosted).to receive(:on?).and_return(hosted)

  def stored = Household.where(id: account.household_id).pick(:entry_count)

  # The statements the request the block makes runs on +plan+ in hosted mode beyond those it runs with the mode off.
  # +setup+ puts the collection back before each of the two. Hosted, the request starts from a stored count that is
  # current, or from none with +counted+ false.
  def extra(plan, setup: -> { }, counted: true)
    Household.where(id: account.household_id).update_all(plan_key: plan)
    without, with = [ false, true ].map do |hosted|
      mode(hosted)
      setup.call
      counted ? Household::EntryCount.recount!(account.household_id) : Household.where(id: account.household_id).update_all(entry_count: nil)
      statements { yield }.size
    end
    with - without
  end

  def one_lot
    -> do
      Lot.delete_all
      Location.delete_all
      BulkRemoval.delete_all
      ImportUpload.find_each(&:destroy!)
      create(:lot, account:, entry: held, finish: "nonfoil")
    end
  end

  def add(entry, finish: "nonfoil") = post(catalog_entry_lots_path(entry), params: { lot: { quantity: "1", finish: } })

  def preview
    data = import_file(user, [ import_row(fresh, finish: "nonfoil") ])
    post collection_import_preview_path, params: { export_file: import_upload_file(data) }
  end

  def apply = post(collection_import_path, params: { fingerprint: account.reload.import_upload(user).fingerprint, confirm_removal: "1" })

  def remove_all = post(collection_bulk_removals_path)

  def undo_last = post(collection_bulk_removal_undo_path(account.bulk_removals.sole), params: { return_to: collection_path })

  it "runs no query that names households on an add or a page, and stores no count, with hosted mode off", :aggregate_failures do # AC-6.3
    mode(false)

    ran = statements do
      add(held)
      get collection_path
      get catalog_entry_path(held)
    end

    expect(account.lots.count).to eq(1)
    expect(ran.grep(/\bhouseholds\b/)).to be_empty
    expect(stored).to be_nil
  end

  it "adds one query to a page, and two more when nothing is stored", :aggregate_failures do
    page = -> { get collection_path }

    expect(extra("free", setup: one_lot, &page)).to be <= 1
    expect(extra("free", setup: one_lot, counted: false, &page)).to be <= 3
    expect(extra("family", setup: one_lot, &page)).to be <= 1
  end

  # An add runs the gate's queries and then what follows any write: one read, and one write when the stored count changes
  # or has to be forgotten.
  # In another finish, so that it makes a lot and the gate is asked; a copy of a held lot asks the gate nothing.
  it "adds the gate's queries and the read after it to an add of a held printing", :aggregate_failures do
    expect(extra("free", setup: one_lot) { add(held, finish: "foil") }).to be <= 2 + 1
    expect(extra("family", setup: one_lot) { add(held, finish: "foil") }).to be <= 1 + 2
    expect(extra("free", setup: one_lot) { add(held) }).to be <= 1
  end

  it "adds the gate's queries and the read and write after it to an add of a new printing", :aggregate_failures do
    expect(extra("free", setup: one_lot) { add(fresh) }).to be <= 3 + 2
    expect(extra("family", setup: one_lot) { add(fresh) }).to be <= 1 + 2
    expect(extra("family", setup: one_lot, counted: false) { add(fresh) }).to be <= 1 + 1
  end

  it "adds one read to a write that adds nothing, and a write only to forget a count", :aggregate_failures do
    named = -> { post locations_path, params: { location: { name: "Box" } } }

    expect(extra("free", setup: one_lot, &named)).to be <= 1
    expect(extra("family", setup: one_lot, &named)).to be <= 2
  end

  # Beside its own, each is followed, as any write is, by one read and by a write when the count changed or is forgotten:
  # the figures after the first plus. The preview also draws a page, whose banner reads the household once.
  describe "an import, a bulk removal and its Undo" do
    def previewed
      -> do
        one_lot.call
        preview
      end
    end

    def selected
      -> do
        one_lot.call
        select_everything(user, account)
      end
    end

    def removed
      -> do
        selected.call
        remove_all
      end
    end

    %w[free family].each do |plan|
      it "adds at most the household and one count or one read of lots to each, on the #{plan} plan", :aggregate_failures do
        expect(extra(plan, setup: one_lot) { preview }).to be <= 2 + 2 + 1
        expect(extra(plan, setup: previewed) { apply }).to be <= 2 + 2
        expect(extra(plan, setup: selected) { remove_all }).to be <= 1 + 2
        expect(extra(plan, setup: removed) { undo_last }).to be <= 2 + 2
      end
    end
  end
end

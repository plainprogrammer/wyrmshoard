require "rails_helper"

# Spec 174 decision 8, AC-2.9 to AC-2.12: an import is judged by the household count it would leave, at the preview and
# again inside the apply's write, and is all or nothing.
RSpec.describe "A plan's printing limit on an import", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }

  before { sign_in_as(user) }

  def html = Nokogiri::HTML5(response.body)

  # The page's own verdicts, leaving out other alerts such as a catalog that isn't loaded.
  def alerts = html.css(".c-status__message--alert").map { it.text.squish }.grep(/\AThis file/)

  def added = html.css(".c-stat").find { it.at_css("dt").text == "Lots added" }&.at_css("dd")&.text

  def apply_button = html.at_css("input[type=submit][value='Apply import']")

  def refusal(count, subject = "you would have")
    "This file can't be applied: #{subject} #{count} different printings, and the Free plan takes no new one past 550. " \
      "Remove some, or ask whoever runs this site for a larger plan."
  end

  def new_printings(count) = Array.new(count) { import_printing }

  # The rows a file writes for +entries+, or for the printings with those ids, one nonfoil copy each.
  def rows(entries)
    entries = Catalog::Entry.where(id: entries).to_a if entries.first.is_a?(Integer)
    ActiveRecord::Associations::Preloader.new(records: entries, associations: :set).call
    entries.map { import_row(it, finish: "nonfoil") }
  end

  def preview(lots, data: import_file(user, lots), **params)
    post collection_import_preview_path, params: { export_file: import_upload_file(data), **params }
  end

  def apply(**params)
    upload = params[:kind] == "shared" ? household_collection_of(user).import_upload(user) : account.reload.import_upload(user)
    post collection_import_path, params: { fingerprint: upload.fingerprint, confirm_removal: "1", **params }
  end

  # Stores the file as a preview would have before the household grew, then applies it.
  def store_and_apply(lots)
    store_import!(account:, data: import_file(user, lots))
    apply
  end

  def printings_held = Household::EntryCount.live(account.household_id)

  def collection_rows = account.lots.order(:id).map(&:attributes)

  context "when hosted", :hosted do
    it "previews a file that would reach 560 with the sentence, no Apply and no stored upload", :aggregate_failures do # AC-2.9
      held = fill_printings(account, 540)

      preview(rows(held) + rows(new_printings(20)))

      expect([ response.status, alerts, added ]).to eq([ 200, [ refusal("560") ], "20" ])
      expect([ apply_button, ImportUpload.count ]).to eq([ nil, 0 ])
      expect(response.body).not_to include("This file can be applied")
    end

    it "refuses an apply whose household grew since the preview, changing nothing", :aggregate_failures do # AC-2.10
      member = join_household(create(:user, name: "Sam"), of: user)
      Household.where(id: account.household_id).update_all(plan_key: "free")
      fill_printings(member.account, 530)
      data = import_file_v3(user, new_printings(10).map { import_row(it, location: "Box") }, locations: [ "Box" ], currency: "EUR")
      preview(nil, data:, **drawn_for_own)
      expect(apply_button).to be_present
      fill_printings(member.account, 15)

      apply(**drawn_for_own)

      expect([ response.status, alerts, apply_button ]).to eq([ 422, [ refusal("555", "the household would have") ], nil ])
      expect([ account.lots.count, account.locations.count, account.reload.currency, ImportUpload.count ]).to eq([ 0, 0, "USD", 0 ])
    end

    it "applies a file that reaches exactly 550", :aggregate_failures do # AC-2.11
      held = fill_printings(account, 540)

      preview(rows(held) + rows(new_printings(10)))
      apply

      expect([ response.status, printings_held ]).to eq([ 303, 550 ])
    end

    it "applies a file adding no new printing at 600", :aggregate_failures do # AC-2.11
      held = fill_printings(account, 600)

      preview(rows(held).map { it.merge("quantity" => 3) })
      apply

      expect([ response.status, account.lots.sum(:quantity), printings_held ]).to eq([ 303, 1_800, 600 ])
    end

    it "applies a file that removes 100 printings and adds 10 to a household at 600", :aggregate_failures do # AC-2.11
      held = fill_printings(account, 600)

      preview(rows(held.drop(100)) + rows(new_printings(10)))
      apply

      expect([ response.status, printings_held ]).to eq([ 303, 510 ])
    end

    it "refuses a file that removes ten and adds ten new ones at 600", :aggregate_failures do # AC-2.11
      held = fill_printings(account, 600)
      lots = rows(held.drop(10)) + rows(new_printings(10))
      before = collection_rows

      preview(lots)
      expect([ response.status, alerts ]).to eq([ 200, [ refusal("600") ] ])

      store_and_apply(lots)

      expect([ response.status, alerts, collection_rows == before, ImportUpload.count ]).to eq([ 422, [ refusal("600") ], true, 0 ])
    end

    it "counts every account of the household for an import into the household collection", :aggregate_failures do # AC-2.12
      member = join_household(create(:user, name: "Sam"), of: user)
      Household.where(id: account.household_id).update_all(plan_key: "free")
      theirs = fill_printings(member.account, 545)
      use_household_collection(user)

      preview(rows(new_printings(6)), **drawn_for_household)
      expect(alerts).to eq([ refusal("551", "the household would have") ])

      preview(rows(new_printings(5)) + rows(theirs.first(1)), **drawn_for_household)
      expect([ alerts, added ]).to eq([ [], "6" ])

      apply(**drawn_for_household)
      expect([ response.status, printings_held ]).to eq([ 303, 550 ])
    end

    it "previews and applies as before on a plan without a limit", :aggregate_failures do
      Household.where(id: account.household_id).update_all(plan_key: "family")
      held = fill_printings(account, 600)

      preview(rows(held) + rows(new_printings(1)))
      expect([ alerts, apply_button.nil? ]).to eq([ [], false ])
      apply

      expect([ response.status, printings_held ]).to eq([ 303, 601 ])
    end
  end

  context "with hosted mode off", hosted: false do
    it "previews and applies as before, naming no household's plan or count", :aggregate_failures do # AC-6.1, AC-6.3
      Household.where(id: account.household_id).update_all(plan_key: "free")
      held = fill_printings(account, 600)
      lots = rows(held) + rows(new_printings(1))
      statements = []
      recorder = ->(*, payload) { statements << payload[:sql] }

      ActiveSupport::Notifications.subscribed(recorder, "sql.active_record") do
        preview(lots)
        apply
      end

      expect([ response.status, printings_held ]).to eq([ 303, 601 ])
      expect(statements.grep(/plan_key|entry_count|"households"/)).to be_empty
    end
  end
end

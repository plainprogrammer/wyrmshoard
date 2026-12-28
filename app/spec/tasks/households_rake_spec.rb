require "rails_helper"
require "rake"

# Spec 174 AC-5.3: the operator's recount.
RSpec.describe "households rake tasks", type: :task do # rubocop:disable RSpec/DescribeClass -- rake tasks have no class
  before { Rails.application.load_tasks unless Rake::Task.task_defined?("households:recount") }

  after { Rake::Task["households:recount"].reenable }

  def rows = Household.order(:id).map { it.attributes.except("entry_count") }

  it "recounts every household and says how many", :aggregate_failures do
    wrong, uncounted = Array.new(2) { create(:user).account }
    fill_printings(wrong, 3)
    fill_printings(uncounted, 2)
    Household.where(id: wrong.household_id).update_all(entry_count: 99)
    before = rows

    expect { Rake::Task["households:recount"].invoke }.to output("Recounted 2 households.\n").to_stdout

    expect(Household.order(:id).pluck(:entry_count)).to eq([ 3, 2 ])
    expect(rows).to eq(before)
  end
end

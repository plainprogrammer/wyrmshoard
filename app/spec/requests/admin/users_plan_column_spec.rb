require "rails_helper"

# Spec 162 AC-1.1 to AC-1.4, AC-1.11, AC-1.13, AC-4.1 and AC-4.3: with hosted mode on the admin users page names each
# user's household's plan and links to the page that sets it; with it off the page is as it was; no page or file of a
# collector says anything of a plan.
RSpec.describe "The plan on the admin users page", type: :request do
  let!(:admin) { create(:admin, name: "Ann") }

  def main = Nokogiri::HTML5(response.body).at_css("main")
  def users_table = main.at_css("table")
  def headers = users_table.css("th").map { it.text.squish }
  def user_row(user) = users_table.css("tbody tr").find { it.at_css(".c-table__sub").text.include?(user.email_address) }
  def plan_cell(user) = user_row(user).css("td")[4].text.squish
  def under_name(user) = user_row(user).at_css(".c-table__sub").text.squish
  def plan_links(user) = user_row(user).css(".c-menu__list a").select { it.text.squish == "Change plan…" }.map { it["href"] }

  def put_on(user, key) = Membership.find_by!(user_id: user.id).household.update!(plan_key: key)

  # A household of +names+, the first its manager, joined in that order.
  def household_of(*names)
    owner = create(:user, name: names.first)
    [ owner, *names.drop(1).map { join_household(create(:user, name: it), of: owner) } ]
  end

  describe "when hosted", :hosted do
    before { sign_in_as(admin) }

    it "names each user's plan", :aggregate_failures do
      ada, sam = household_of("Ada", "Sam")
      put_on(ada, "family")

      get admin_users_path

      expect(headers).to eq(%w[Name Email Role Household Plan Copies Actions])
      expect([ plan_cell(ada), plan_cell(sam), plan_cell(admin) ]).to eq(%w[Family Family Free])
      expect(under_name(ada)).to end_with("· Ada's household · Family plan")
      expect(under_name(admin)).to end_with("· Ann's household · only member · Free plan")
    end

    it "offers Change plan on every row, the admin's included", :aggregate_failures do
      users = [ admin, *household_of("Ada", "Sam"), create(:user, name: "Bo") ]

      get admin_users_path

      users.each { expect(plan_links(it)).to eq([ edit_admin_user_plan_path(it) ]) }
      expect(user_row(admin).css(".c-menu__item").map { it.text.squish }).to eq([ "Edit", "Change plan…" ])
      expect(user_row(users.last).css(".c-menu__item").map { it.text.squish }).to eq([ "Edit", "Change plan…", "Delete…" ])
    end

    it "shows a changed plan on every member's row", :aggregate_failures do
      members = household_of("Ada", "Sam", "Noor")
      get edit_admin_user_plan_path(members.second)
      stamp = main.at_css("input[name=household_stamp]")["value"]

      patch admin_user_plan_path(members.second), params: { plan_key: "family", household_stamp: stamp }
      follow_redirect!

      expect(members.map { plan_cell(it) }).to eq(%w[Family Family Family])
      expect(plan_cell(admin)).to eq("Free")
    end

    it "shows Unknown for a key the registry lacks", :aggregate_failures do
      Membership.find_by!(user_id: admin.id).household.update_column(:plan_key, "gold")

      get admin_users_path

      expect(plan_cell(admin)).to eq("Unknown")
      expect(under_name(admin)).to end_with("· Unknown plan")
    end
  end

  it "shows no plan with hosted mode off", :aggregate_failures, hosted: false do
    ada, = household_of("Ada", "Sam")
    put_on(ada, "family")
    create(:user, name: "Bo").membership.household.update_column(:plan_key, "gold")
    sign_in_as(admin)

    get admin_users_path

    expect(headers).to eq(%w[Name Email Role Household Copies Actions])
    expect(main.text).not_to include("Change plan")
    [ *Household::Plan::ALL.map(&:name), "Unknown" ].each { |name| expect(main.text).not_to include(name), "the page says #{name.inspect}" }
  end

  it "runs no more queries for plans, however many households", :aggregate_failures do
    sign_in_as(admin)
    allow(Hosted).to receive(:on?).and_return(true)
    get admin_users_path # the first request makes the instance's settings row
    one = count_queries { get admin_users_path }

    3.times { household_of("Owner #{it}", "Second #{it}", "Third #{it}") }
    several = count_queries { get admin_users_path }
    expect(headers).to include("Plan")

    allow(Hosted).to receive(:on?).and_return(false)
    unhosted = count_queries { get admin_users_path }
    expect(headers).not_to include("Plan")

    expect([ several, unhosted ]).to eq([ one, one ])
  end

  # A signed-in member's own export, the household collection's, and the household page.
  def exports_and_household_page(user)
    sign_in_as(user)
    paths = [ collection_export_path(kind: "personal"), collection_export_path(kind: "shared"), household_path ]
    paths.map do |path|
      path == paths.first ? use_own_collection(user) : use_household_collection(user)
      get path
      expect(response).to have_http_status(:ok), "#{path} answered #{response.status}"
      response.body
    end
  end

  in_both_hosted_modes do
    it "says nothing of a plan in an export or on the household page", :aggregate_failures do
      ada, sam = household_of("Ada", "Sam")
      put_on(ada, "family_plus")
      create(:lot, account: ada.account)
      create(:lot, account: household_collection_of(ada))

      bodies = exports_and_household_page(sam)

      expect(bodies.first(2)).to all(include("format_version"))
      bodies.each { expect(it).not_to include("plan_key", "family_plus", Household::Plan.find("family_plus").name) }
    end
  end
end

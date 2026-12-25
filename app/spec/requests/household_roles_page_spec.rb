require "rails_helper"

# Spec 130 decision 5: what each member row's menu on the household page offers, by who reads it.
RSpec.describe "The role actions on the household page", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  before do
    travel_to(Time.utc(2026, 12, 1)) { ada }
    travel_to(Time.utc(2026, 12, 2)) { join_household(sam, of: ada) }
  end

  def html = Nokogiri::HTML5(response.body)
  def main = html.at("main.c-household")
  def make_manager(user) = Membership.find_by!(user_id: user.id).update!(role: "manager")
  def join_next(name) = travel_to(Time.utc(2026, 12, 3)) { join_household(create(:user, name:), of: ada) }

  def switch_to(user)
    delete session_path # signing in while signed in only redirects
    sign_in_as(user)
  end

  # The names whose rows have a menu, each with what the menu holds, a separator as `:separator`.
  def row_menus
    get household_path
    main.css(".c-members li .c-menu").map do |menu|
      [ menu.at("summary")["aria-label"], menu.at(".c-menu__list").element_children.map { item_of(it) } ]
    end
  end

  def item_of(element)
    element["class"] == "c-menu__sep" ? :separator : [ element.text, element["href"], element["class"] ]
  end

  def plain_menu(user)
    [ "Actions for #{user.name}",
      [ [ "Make manager", new_household_member_promotion_path(user.id), "c-menu__item" ], :separator,
        [ "Remove from household", new_household_member_removal_path(user.id), "c-menu__item c-menu__item--danger" ] ] ]
  end

  def own_menu(user)
    [ "Actions for #{user.name}", [ [ "Stop being a manager", new_household_membership_demotion_path, "c-menu__item" ] ] ]
  end

  it "gives a manager a menu to promote or remove each plain member", :aggregate_failures do
    noor = join_next("Noor")
    pim = join_next("Pim")
    make_manager(pim)
    sign_in_as(ada)

    expect(row_menus.drop(1)).to eq([ plain_menu(sam), plain_menu(noor) ])
    expect(main.css(".c-members li").last.at(".c-menu")).to be_nil
  end

  it "gives a promoted member the manager's page", :aggregate_failures do
    noor = join_next("Noor")
    sign_in_as(ada)
    post household_member_promotion_path(sam.id)
    switch_to(sam)

    expect(row_menus).to eq([ own_menu(sam), plain_menu(noor) ])
    expect(main.css("h2").map(&:text)).to include("Invitation code")
    expect(main.css(".c-members li").first.at(".c-menu")).to be_nil
  end

  it "offers stepping down on the manager's own row beside another manager, alone there" do
    make_manager(sam)
    sign_in_as(ada)

    expect(row_menus).to eq([ own_menu(ada) ])
  end

  it "gives the only manager's own row no menu", :aggregate_failures do
    sign_in_as(ada)
    get household_path

    expect(main.css(".c-members li").first.at(".c-members__name").text.squish).to eq("Ada (you)")
    expect(main.css(".c-members li").first.at(".c-menu")).to be_nil
  end

  it "gives a stepped-down manager no row menu", :aggregate_failures do
    make_manager(sam)
    join_next("Noor")
    Membership.find_by!(user_id: ada.id).update!(role: "member")
    sign_in_as(ada)

    expect(row_menus).to be_empty
    expect(main.css(".c-members li").size).to eq(3)
  end

  it "gives the stepped-down member's row both items again", :aggregate_failures do
    make_manager(sam)
    sign_in_as(sam)
    post household_membership_demotion_path
    switch_to(ada)

    expect(row_menus).to eq([ plain_menu(sam) ])
  end

  it "draws a household of one with no menu", :aggregate_failures do
    olga = create(:user, name: "Olga")
    sign_in_as(olga)
    expect(row_menus).to be_empty
    expect(main.css(".c-members")).to be_empty

    create(:lot, account: household_collection_of(ada))
    sam.destroy!
    switch_to(ada)

    expect(row_menus).to be_empty
    expect(main.css(".c-members li").size).to eq(1)
  end

  it "gives a plain member no menu", :aggregate_failures do
    join_next("Noor")
    sign_in_as(sam)

    expect(row_menus).to be_empty
    expect(main.css(".c-members li").size).to eq(3)
  end

  it "runs as many queries for three members as for two", :aggregate_failures do
    sign_in_as(ada)
    get household_path # warm: the first request loads the schema
    two = count_queries { get household_path }

    make_manager(join_next("Noor"))
    three = count_queries { get household_path }

    expect(main.css(".c-members li").size).to eq(3)
    expect(three).to eq(two)
  end
end

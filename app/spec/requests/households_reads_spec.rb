require "rails_helper"

# Spec 120 decision 13, AC-3.6 and AC-3.8 (superseding spec 090 AC-4.1 and AC-4.5 in part): outside its own pages the app says
# "Household" only in the links to it, and a household of several members changes nothing about what a collector's pages
# offer. A request of these pages reads no more of a household than whether households show (spec 123 decision 4), which
# names memberships and accounts and never a household or a code.
RSpec.describe "What other pages say and read of a household", type: :request do
  let!(:admin) { create(:admin, name: "Ann") }
  let(:collector_paths) { [ collection_path, collection_path(view: "table"), more_path, catalog_entries_path ] }

  # What such a page may not run: whether households show is asked of memberships and accounts alone.
  def beyond_whether_households_show(statements) = statements.grep(/\b(households|household_invitations)\b/i)

  def statements_naming_household_tables(&)
    seen = []
    ActiveSupport::Notifications.subscribed(->(*, payload) { seen << payload[:sql] if payload[:sql].match?(/\b(households|memberships|household_invitations)\b/i) },
      "sql.active_record", &)
    seen
  end

  # The page's text and markup without the links to the household page, so what is left must not say the word.
  def without_household_links
    page = Nokogiri::HTML5(response.body)
    page.css("a[href='#{household_path}']").remove
    page.to_html.downcase
  end

  def expect_the_word_only_in_the_links(paths)
    seen = statements_naming_household_tables do
      paths.each do |path|
        get path
        expect(response).to have_http_status(:ok), "#{path} answered #{response.status}"
        expect(Nokogiri::HTML5(response.body).at_css(".c-appbar .c-menu__list a[href='#{household_path}']")&.text).to eq("Household"), "#{path} has no link"
        expect(without_household_links).not_to include("household"), "#{path} says household"
      end
    end
    expect(beyond_whether_households_show(seen)).to be_empty
  end

  it "says household only in the links to it, to an admin (AC-3.6)", :aggregate_failures do
    sign_in_as(admin)

    expect_the_word_only_in_the_links([ *collector_paths, admin_users_path ])
  end

  it "says household only in the links to it, to a collector who is not an admin (AC-3.6)", :aggregate_failures do
    sign_in_as(create(:user))

    expect_the_word_only_in_the_links(collector_paths)
  end

  it "shows no signed-out page the word (AC-3.6)", :aggregate_failures do
    seen = statements_naming_household_tables do
      [ new_session_path, new_registration_path ].each do |path|
        get path
        expect(response.body.downcase).not_to include("household"), "#{path} says household"
      end
    end
    expect(seen).to be_empty
  end

  it "lists users as before: a row, its copies and the same buttons", :aggregate_failures do
    sign_in_as(admin)
    bo = create(:user, name: "Bo")
    create(:lot, account: bo.account, quantity: 3)

    get admin_users_path

    expect(response.body).to include("Bo", '<td class="is-num">3</td>')
    expect(without_household_links).not_to include("household")
  end

  # Every page a household could change, for +user+, with something on each that could be moved.
  def pages_of(user)
    account = user.account
    lot = create(:lot, account:, location: create(:location, account:))
    create(:deck, account:)
    create(:wish, account:)
    [ collection_path, collection_path(view: "table", bulk: 1), catalog_entry_path(lot.entry), decks_path, locations_path, wishes_path,
      more_path, household_path ]
  end

  def expect_no_switch_or_working_line(path)
    get path
    expect(response).to have_http_status(:ok), "#{path} answered #{response.status}"
    expect(response.body).not_to include("Working in:", "Move to household", "Move to my collection")
    expect(Nokogiri::HTML5(response.body).css(".c-scope")).to be_empty, "#{path} has a collection switch"
  end

  it "shows no switch or working line in a household of two (AC-3.8)", :aggregate_failures do
    sam = join_household(create(:user, name: "Sam"), of: admin)

    [ admin, sam ].each do |user|
      delete session_path # signing in while signed in only redirects
      sign_in_as(user)
      pages_of(user).each { expect_no_switch_or_working_line(it) }

      get collection_path(view: "table", bulk: 1)
      expect(response.body).to include("Move to…") # between locations, which stays
    end
  end
end

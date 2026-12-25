require "rails_helper"

# Spec 122 in a real browser: what request specs can't see, that the row menu leads to the removal, that Turbo's prefetch and
# the pages it keeps don't make the removed member's alert show twice or not at all, and that the pages hold names of 100
# characters at phone widths.
RSpec.describe "Household departures in the browser", type: :system do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  before { join_household(sam, of: ada) }

  it "removes a member through the row menu (AC-2.1 to AC-2.3)", :aggregate_failures do
    system_sign_in_as(ada)
    visit household_path

    find("summary[aria-label='Actions for Sam']").click
    click_link "Remove from household"
    expect(page).to have_css(".c-confirm h1", text: "Remove Sam from Ada's household?")
    click_button "Remove Sam"

    expect(page).to have_css("#status", text: "Removed Sam from the household.")
    expect(page).to have_css("h1", exact_text: "Household")
    expect(page).to have_no_css(".c-members")
  end

  it "leaves through the Leave section (AC-1.1 to AC-1.3)", :aggregate_failures do
    system_sign_in_as(sam)
    visit household_path

    click_link "Leave household"
    expect(page).to have_css(".c-confirm h1", text: "Leave Ada's household?")
    click_button "Leave household"

    expect(page).to have_css("#status", text: "You left Ada's household.")
    expect(page).to have_css("h1", exact_text: "Household")
    expect(page).to have_no_css(".c-members")
  end

  describe "the removed member's alert" do
    def arrive_at(heading)
      expect(page).to have_css("h1", exact_text: heading)
      wait_for_turbo_idle
    end

    # Follows a link of the header, as a person does: the pointer goes to it first, so Turbo may prefetch the page.
    def follow(link)
      within(".c-appbar__nav") { click_link link }
      arrive_at(link)
    end

    def alerted? = page.has_css?("#status .c-status__message--alert", text: "You're no longer in Ada's household.", wait: 0)

    # Whether the status line has no child at all, not even whitespace, so `.c-status:empty` takes it off the page.
    def status_empty? = page.evaluate_script("document.getElementById('status').matches(':empty')")

    # Back to a page of this history, which Turbo draws from the copy it kept.
    def expect_no_alert_back_at(heading)
      page.go_back
      arrive_at(heading)
      expect(page).to have_no_css("#status .c-status__message")
      expect(status_empty?).to be(true), "an empty strip stands on #{heading}"
    end

    # Signing in draws a page, which would use the alert up, so Sam signs in first. Decks and Locations are pages Turbo keeps
    # for Back; the collection, Search and the Wishlist it asks for again, which would prove nothing about the kept page.
    it "tells the removed member once (AC-3.1)", :aggregate_failures do
      system_sign_in_as(sam)
      wait_for_turbo_idle
      Household::Leaving.new(user: ada).remove!(sam.id)

      shown = [ "Decks", "Locations" ].map do |link|
        follow(link)
        alerted?
      end
      expect(shown.count(true)).to eq(1), "shown on Decks and Locations: #{shown}"

      follow("Wishlist")
      expect(page).to have_no_css("#status .c-status__message")
      [ "Locations", "Decks" ].each { expect_no_alert_back_at(it) }
    end
  end

  describe "at 345px and 361px with names of 100 characters and no space (AC-4.6)" do
    let(:ada) { create(:user, name: "A" * 100) }
    let(:sam) { create(:user, name: "M" * 100) }
    let(:household_name) { "H" * 100 }

    before { ada.membership.household.update!(name: household_name) }

    def expect_to_fit(path, ready:)
      [ 345, 361 ].each do |viewport|
        expect(open_in_viewport_frame(path, viewport:, ready:)).to eq(viewport)
        expect(narrow_frame_fits?).to be(true), "#{path} scrolls sideways at #{viewport}px"
        within_narrow_frame { yield viewport } if block_given?
      end
    end

    def menu_left = page.evaluate_script("document.querySelector('.c-members .c-menu__list').getBoundingClientRect().left")

    it "fits the manager's page with a row menu open", :aggregate_failures do
      invitation_code_for(ada)
      system_sign_in_as(ada)

      expect_to_fit(household_path, ready: ".c-members .c-menu") do |viewport|
        find(".c-members summary").click
        expect(page).to have_css(".c-members .c-menu__item", text: "Remove from household")
        expect(page_fits_sideways?).to be(true), "the open menu scrolls the page sideways at #{viewport}px"
        expect(menu_left).to be >= 0, "the open menu is cut off at the left at #{viewport}px"
      end
    end

    it "fits the removal confirmation", :aggregate_failures do
      system_sign_in_as(ada)

      expect_to_fit(new_household_member_removal_path(sam.id), ready: ".c-confirm .c-btn--danger")
    end

    it "fits the leave confirmation", :aggregate_failures do
      system_sign_in_as(sam)

      expect_to_fit(new_household_membership_removal_path, ready: ".c-confirm .c-btn--danger")
    end

    it "fits the only manager's refusal", :aggregate_failures do
      system_sign_in_as(ada)

      expect_to_fit(new_household_membership_removal_path, ready: ".c-confirm .c-btn--secondary") do
        expect(page).to have_css("h1", text: "You're the only manager")
      end
    end

    # A first load uses the alert up, so it is owed again before each one, the second for the scrollbar's width included,
    # which is why `open_in_viewport_frame` can't serve here.
    def open_with_the_alert(width)
      sam.update_column(:removed_from_household, household_name)
      open_in_narrow_frame(collection_path, width:, ready: "#status .c-status__message--alert")
      within_narrow_frame { page.evaluate_script("window.innerWidth - document.documentElement.clientWidth") }
    end

    def expect_the_alert_to_fit(viewport)
      scrollbar = open_with_the_alert(viewport + 15)
      open_with_the_alert(viewport + scrollbar) if scrollbar != 15
      within_narrow_frame do
        expect(page.evaluate_script("document.documentElement.clientWidth")).to eq(viewport)
        expect(page_fits_sideways?).to be(true), "the alert scrolls the page sideways at #{viewport}px"
      end
    end

    it "fits a page with the alert", :aggregate_failures do
      system_sign_in_as(sam)

      [ 345, 361 ].each { expect_the_alert_to_fit(it) }
    end
  end
end

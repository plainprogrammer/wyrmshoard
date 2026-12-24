require "rails_helper"

# Spec 120 decisions 7 and 11 in a real browser: what request specs can't see, that Turbo draws each step of a join, and
# that the page holds names of 100 characters at phone widths.
RSpec.describe "Households in the browser", type: :system do
  describe "joining" do
    let(:ada) { create(:user, name: "Ada") }
    let(:sam) { create(:user, name: "Sam") }

    # Creates a code on Ada's page and hands back what it shows, then leaves the browser signed out.
    def code_created_on_the_page
      system_sign_in_as(ada)
      visit household_path
      click_button "Create an invitation code"
      code = find(".c-code").text
      Capybara.reset_sessions!
      code
    end

    def open_household_from_the_account_menu
      find(".c-appbar summary.c-avatar").click
      within(".c-appbar") { click_link "Household" }
    end

    it "joins through the browser (AC-2.1, AC-2.2)", :aggregate_failures do
      code = code_created_on_the_page
      system_sign_in_as(sam)
      open_household_from_the_account_menu

      fill_in "Invitation code", with: code.delete("-").downcase
      click_button "Join"
      expect(page).to have_css(".c-confirm h1", text: "Join Ada's household?")
      click_button "Join household"

      expect(page).to have_css("#status", text: "You joined Ada's household.")
      expect(page).to have_css(".c-members li", count: 2)
      expect(all(".c-members__name").map(&:text)).to eq([ "Ada", "Sam (you)" ])
    end

    it "shows a wrong code's error on the page", :aggregate_failures do
      system_sign_in_as(sam)
      visit household_path

      fill_in "Invitation code", with: "0000-0000"
      click_button "Join"

      expect(page).to have_css(".c-field--invalid .c-field__error", text: "That code isn't valid. Ask for a new one.")
      expect(page).to have_field("Invitation code", with: "0000-0000")
    end
  end

  # AC-3.7. The widths are viewports, as a phone of that width has (`open_in_viewport_frame`).
  describe "at 345px and 361px with names of 100 characters and no space" do
    let(:manager) { create(:user, name: "A" * 100) }
    let(:household_name) { "H" * 100 }

    before { manager.membership.household.update!(name: household_name) }

    def expect_to_fit(path, ready:)
      [ 345, 361 ].each do |viewport|
        expect(open_in_viewport_frame(path, viewport:, ready:)).to eq(viewport)
        expect(narrow_frame_fits?).to be(true), "#{path} scrolls sideways at #{viewport}px"
      end
    end

    it "fits the manager's page with a code", :aggregate_failures do
      join_household(create(:user, name: "M" * 100), of: manager)
      invitation_code_for(manager)
      system_sign_in_as(manager)

      expect_to_fit(household_path, ready: ".c-code")
    end

    it "fits the page of a household of one with a code", :aggregate_failures do
      invitation_code_for(manager)
      system_sign_in_as(manager)

      expect_to_fit(household_path, ready: ".c-code")
    end

    # The confirmation is a POST's answer with no address, so it is reached by sending the code from the page in the frame.
    it "fits the confirmation", :aggregate_failures do
      code = invitation_code_for(manager)
      system_sign_in_as(create(:user, name: "J" * 100))

      [ 345, 361 ].each do |viewport|
        open_in_viewport_frame(household_path, viewport:, ready: "#invitation_code")
        within_narrow_frame do
          fill_in "Invitation code", with: code
          click_button "Join"
          expect(page).to have_css(".c-confirm h1", text: household_name)
          expect(page.evaluate_script("document.documentElement.clientWidth")).to eq(viewport)
          expect(page_fits_sideways?).to be(true), "the confirmation scrolls sideways at #{viewport}px"
        end
      end
    end
  end
end

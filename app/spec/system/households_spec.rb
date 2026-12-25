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

    # The code is sent by a full-page POST, so the confirmation sits in the browser's history at an address of its own, which
    # Back asks for again. Turbo keeps no snapshot of it (decision 5).
    def enter(code)
      fill_in "Invitation code", with: code
      click_button "Join"
    end

    # Goes Back and returns once the page Back asked for has replaced this one. This page can look just like that one (the
    # same h1, no confirmation), so only the mark on its body tells them apart: without the wait the example carries on in a
    # page that is about to be replaced (#573). The first wait lets a visit still on its way (Cancel's) draw its page and
    # enter the history, or that render would take the mark with it.
    def go_back_to_the_household_page(heading: "Household")
      wait_for_turbo_idle
      page.execute_script("document.body.dataset.beforeBack = 'true'")
      page.go_back
      expect(page).to have_no_css("body[data-before-back]")
      wait_for_turbo_idle
      expect(page).to have_css("h1", exact_text: heading)
      expect(page).to have_no_css(".c-confirm")
    end

    it "comes back to the household page on Back after Cancel and after a wrong code (AC-2.15)", :aggregate_failures do
      code = invitation_code_for(ada)
      system_sign_in_as(sam)
      visit household_path

      enter(code)
      click_link "Cancel"
      go_back_to_the_household_page

      enter("0000-0000")
      expect(page).to have_css(".c-field--invalid")
      visit collection_path
      go_back_to_the_household_page
    end

    it "comes back to the household page on Back after joining (AC-2.15)", :aggregate_failures do
      code = invitation_code_for(ada)
      system_sign_in_as(sam)
      visit household_path

      enter(code)
      click_button "Join household"
      expect(page).to have_css(".c-members li", count: 2)
      go_back_to_the_household_page(heading: "Ada's household")
    end

    it "shows the household page on a reload of the confirmation (AC-2.15)", :aggregate_failures do
      code = invitation_code_for(ada)
      system_sign_in_as(sam)
      visit household_path
      fill_in "Invitation code", with: code
      click_button "Join"
      expect(page).to have_css(".c-confirm")

      page.refresh

      expect(page).to have_css("h1", text: "Household")
      expect(page).to have_field("Invitation code")
      expect(page).to have_no_css(".c-confirm")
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

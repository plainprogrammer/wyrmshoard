require "rails_helper"

# Spec 130 in a real browser: what request specs can't see, that each row menu leads to its role change, that the only
# manager finds the way out through the Leave section, and that the pages hold names of 100 characters at phone widths.
RSpec.describe "Household roles in the browser", type: :system do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  before { join_household(sam, of: ada) }

  def set_role(user, role) = Membership.find_by!(user_id: user.id).update!(role:)

  # A click needs its target clear of the tab bar, which covers the foot of a narrow page.
  def click_clear_of_the_bars(element)
    element.execute_script("this.scrollIntoView({ block: 'center', behavior: 'instant' })")
    element.click
  end

  def open_menu_of(user) = click_clear_of_the_bars(find("summary[aria-label='Actions for #{user.name}']"))

  def member_row(user) = find(".c-members li", text: user.name)

  def promote_through_the_menu(user)
    open_menu_of(user)
    click_link "Make manager"
    click_button "Make #{user.name} a manager"
  end

  it "promotes through the row menu (AC-1.1 to AC-1.3)", :aggregate_failures do
    system_sign_in_as(ada)
    visit household_path

    open_menu_of(sam)
    click_link "Make manager"
    expect(page).to have_css(".c-confirm h1", text: "Make Sam a manager?")
    click_button "Make Sam a manager"

    expect(page).to have_css("#status", text: "Sam is now a manager.")
    expect(member_row(sam)).to have_css(".c-tag", exact_text: "Manager")
    expect(page).to have_no_css("summary[aria-label='Actions for Sam']")
    expect(page).to have_css("summary[aria-label='Actions for Ada']")
  end

  it "steps down through the row menu (AC-2.1 to AC-2.3)", :aggregate_failures do
    set_role(sam, "manager")
    system_sign_in_as(ada)
    visit household_path

    open_menu_of(ada)
    click_link "Stop being a manager"
    expect(page).to have_css(".c-confirm h1", text: "Stop being a manager?")
    click_button "Stop being a manager"

    expect(page).to have_css("#status", text: "You're no longer a manager.")
    expect(member_row(ada)).to have_css(".c-tag", exact_text: "Member")
    expect(page).to have_no_css(".c-members .c-menu")
  end

  # The answer is a redirect to the address the button was on, which the browser must still draw as the refusal.
  it "shows the refusal when the other manager stepped down under the open question (AC-2.8)", :aggregate_failures do
    set_role(sam, "manager")
    system_sign_in_as(ada)
    visit new_household_membership_demotion_path
    expect(page).to have_css(".c-confirm h1", text: "Stop being a manager?")

    set_role(sam, "member")
    click_button "Stop being a manager"

    expect(page).to have_css(".c-confirm h1", text: "You're the only manager")
    expect(page).to have_css(".c-confirm p", text: "Make another member a manager before you stop being one.")
    expect(Membership.find_by!(user_id: ada.id)).to be_manager
  end

  it "lets the only manager hand on and leave (AC-3.1, AC-3.2)", :aggregate_failures do
    system_sign_in_as(ada)
    visit household_path

    click_link "Leave household"
    expect(page).to have_css(".c-confirm h1", text: "You're the only manager")
    click_link "Back to the household"

    promote_through_the_menu(sam)
    expect(page).to have_css("#status", text: "Sam is now a manager.")

    click_link "Leave household"
    expect(page).to have_css(".c-confirm h1", text: "Leave Ada's household?")
    click_button "Leave household"

    expect(page).to have_css("#status", text: "You left Ada's household.")
    expect(page).to have_css("h1", exact_text: "Household")
    expect(page).to have_no_css(".c-members")
    expect(Membership.find_by!(user_id: sam.id)).to be_manager
  end

  describe "at 345px and 361px with names of 100 characters and no space (AC-4.4)" do
    let(:ada) { create(:user, name: "A" * 100) }
    let(:sam) { create(:user, name: "M" * 100) }
    let(:bo) { create(:user, name: "B" * 100) }

    before { ada.membership.household.update!(name: "H" * 100) }

    def add_a_second_manager
      join_household(bo, of: ada)
      set_role(bo, "manager")
    end

    def expect_to_fit(path, ready:)
      [ 345, 361 ].each do |viewport|
        expect(open_in_viewport_frame(path, viewport:, ready:)).to eq(viewport)
        expect(narrow_frame_fits?).to be(true), "#{path} scrolls sideways at #{viewport}px"
        within_narrow_frame { yield viewport } if block_given?
      end
    end

    # Each menu is found by its own summary's label: beside a second manager the first row's menu is the reader's own.
    def menu_left(user)
      page.evaluate_script(<<~JS, "Actions for #{user.name}")
        document.querySelector(`summary[aria-label="${arguments[0]}"]`).parentElement.querySelector(".c-menu__list").getBoundingClientRect().left
      JS
    end

    def expect_open_menu_to_fit(user, item:, viewport:)
      open_menu_of(user)
      expect(page).to have_link(item)
      expect(page_fits_sideways?).to be(true), "the #{item} menu scrolls the page sideways at #{viewport}px"
      expect(menu_left(user)).to be >= 0, "the #{item} menu is cut off at the left at #{viewport}px"
    end

    it "fits the manager's page with each row menu open", :aggregate_failures do
      add_a_second_manager
      system_sign_in_as(ada)

      expect_to_fit(household_path, ready: "summary[aria-label='Actions for #{sam.name}']") do |viewport|
        expect_open_menu_to_fit(ada, item: "Stop being a manager", viewport:)
        expect_open_menu_to_fit(sam, item: "Make manager", viewport:)
      end
    end

    it "fits both confirmations", :aggregate_failures do
      add_a_second_manager
      system_sign_in_as(ada)

      expect_to_fit(new_household_member_promotion_path(sam.id), ready: ".c-confirm .c-btn--primary") do
        expect(page).to have_css("h1", text: "Make #{sam.name} a manager?")
      end
      expect_to_fit(new_household_membership_demotion_path, ready: ".c-confirm .c-btn--primary") do
        expect(page).to have_css("h1", text: "Stop being a manager?")
      end
    end

    it "fits both refusals to the only manager", :aggregate_failures do
      system_sign_in_as(ada)

      expect_to_fit(new_household_membership_removal_path, ready: ".c-confirm .c-btn--secondary") do
        expect(page).to have_css(".c-confirm p", text: "Make another member a manager before you leave.")
      end
      expect_to_fit(new_household_membership_demotion_path, ready: ".c-confirm .c-btn--secondary") do
        expect(page).to have_css(".c-confirm p", text: "Make another member a manager before you stop being one.")
      end
    end

    # Presses a confirmation's button in a frame `width` px wide and returns the width of the landing page's scrollbar.
    # `restore` puts the role back first, so that every call sends the same change.
    def send_in_frame(width, path:, button:, line:, restore:)
      restore.call
      open_in_narrow_frame(path, width:, ready: ".c-confirm .c-btn--primary")
      within_narrow_frame do
        click_clear_of_the_bars(find_button(button))
        expect(page).to have_css("#status .c-status__message", text: line)
        page.evaluate_script("window.innerWidth - document.documentElement.clientWidth")
      end
    end

    # The landing page may gain or lose a scrollbar over the confirmation, so the frame is measured on it, and the change
    # sent again in a frame of the right width when the first guess was wrong.
    def expect_the_line_to_fit(viewport, **change)
      scrollbar = send_in_frame(viewport + 15, **change)
      send_in_frame(viewport + scrollbar, **change) if scrollbar != 15
      within_narrow_frame do
        expect(page.evaluate_script("document.documentElement.clientWidth")).to eq(viewport)
        expect(page_fits_sideways?).to be(true), "\"#{change[:line]}\" scrolls the page sideways at #{viewport}px"
      end
    end

    it "fits both result lines", :aggregate_failures do
      add_a_second_manager
      system_sign_in_as(ada)

      [ 345, 361 ].each do |viewport|
        expect_the_line_to_fit(viewport, path: new_household_member_promotion_path(sam.id), button: "Make #{sam.name} a manager",
          line: "#{sam.name} is now a manager.", restore: -> { set_role(sam, "member") })
      end
      [ 345, 361 ].each do |viewport|
        expect_the_line_to_fit(viewport, path: new_household_membership_demotion_path, button: "Stop being a manager",
          line: "You're no longer a manager.", restore: -> { set_role(ada, "manager") })
      end
    end
  end
end

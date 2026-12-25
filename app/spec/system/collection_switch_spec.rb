require "rails_helper"

# Spec 123 decision 5 and spec 113 AC-1.2: the switch bar in the app's own pages, pressed from the keyboard at a phone's
# width and a wide one. The bar's styles are proved by spec/system/design_system_households_spec.rb.
RSpec.describe "The collection switch", type: :system do
  let(:member) { household_of_two(name: "Sam").last }

  before do
    create(:lot, account: member.account, entry: import_printing(name: "Own Goblin"))
    create(:lot, account: household_collection_of(member), entry: import_printing(name: "House Dragon"))
    member.membership.household.update!(name: "Ada's household")
    system_sign_in_as(member)
  end

  # Focuses the button from the one before it, as a keyboard reaches it, and presses Enter.
  def press_by_keyboard(name)
    button = find(".c-scope button", text: name, exact_text: true)
    page.execute_script("arguments[0].focus()", button)
    button.send_keys(:enter)
  end

  def expect_no_sideways_scroll
    expect(page.evaluate_script("document.documentElement.scrollWidth <= document.documentElement.clientWidth")).to be(true)
  end

  def expect_switching_there_and_back
    expect(page).to have_css(".c-scope button[aria-pressed=true]", text: "My collection")
    expect(page).to have_text("Own Goblin")
    expect_no_sideways_scroll

    press_by_keyboard("Household collection")

    expect(page).to have_css("h1", text: "Household collection")
    expect(page).to have_css(".c-scope--household button[aria-pressed=true]", text: "Household collection")
    expect(page).to have_text("House Dragon").and have_no_text("Own Goblin")
    expect_no_sideways_scroll

    press_by_keyboard("My collection")

    expect(page).to have_css("h1", text: "My collection")
    expect(page).to have_no_css(".c-scope--household")
  end

  it "switches by keyboard at 1280px", :aggregate_failures do
    page.current_window.resize_to(1280, 900)
    visit collection_path

    expect_switching_there_and_back
  end

  it "switches by keyboard at 390px, with no note and nothing scrolling sideways", :aggregate_failures do
    visit more_path # any page outside the frame: the frame is the narrow viewport
    width, = open_in_narrow_frame(collection_path, width: 390, ready: ".c-scope")

    expect(width).to be_between(370, 390)
    within_narrow_frame do
      expect(page).to have_no_css(".c-scope__note")
      expect_switching_there_and_back
    end
  end
end

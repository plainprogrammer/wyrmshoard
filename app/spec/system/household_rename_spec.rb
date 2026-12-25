require "rails_helper"

# Spec 143 in a real browser: what request specs can't see, that the link leads through the form to the new name, and that
# the pages hold a name of 100 characters with no space at phone widths.
RSpec.describe "Renaming a household in the browser", type: :system do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  before { join_household(sam, of: ada) }

  it "renames through the household page (AC-1.3, AC-1.4)", :aggregate_failures do
    system_sign_in_as(ada)
    visit household_path

    click_link "Rename"
    expect(page).to have_field("Name", with: "Ada's household")
    fill_in "Name", with: "Ada's place"
    click_button "Save"

    expect(page).to have_css("#status", text: "Renamed the household to Ada's place.")
    expect(page).to have_css("h1", exact_text: "Ada's place")
  end

  # A derived name ends "'s household", so only a renamed one can be 100 characters with no space at all.
  describe "at 345px and 361px with a name of 100 characters and no space (AC-3.3)" do
    let(:name) { "H" * 100 }

    before { ada.membership.household.update!(name:) }

    # A frame shorter than every page here, so each draws a scrollbar and the viewport stays the width asked for as one
    # page follows another.
    def open_at(viewport, path, ready:)
      expect(open_in_viewport_frame(path, viewport:, ready:, height: 420)).to eq(viewport)
    end

    def expect_to_fit(viewport, what)
      expect(page.evaluate_script("document.documentElement.clientWidth")).to eq(viewport)
      expect(page_fits_sideways?).to be(true), "#{what} scrolls sideways at #{viewport}px"
    end

    # A click needs its target clear of the tab bar, which covers the foot of a narrow page.
    def press(element)
      element.execute_script("this.scrollIntoView({ block: 'center', behavior: 'instant' })")
      element.click
    end

    def save(typed)
      fill_in "Name", with: typed
      press(find_button("Save"))
    end

    it "fits the household page, the Rename page with its longest error and the result line", :aggregate_failures do
      system_sign_in_as(ada)

      [ 345, 361 ].each do |viewport|
        open_at(viewport, household_path, ready: ".c-members")
        within_narrow_frame do
          expect_to_fit(viewport, "the household page")
          press(find_link("Rename"))
          expect(page).to have_field("Name", with: name)
          save("H" * 101)
          expect(page).to have_css(".c-field__error", text: "A name can be at most 100 characters.")
          expect_to_fit(viewport, "the Rename page")
          save(name)
          expect(page).to have_css("#status", text: "Renamed the household to #{name}.")
          expect_to_fit(viewport, "the result line")
        end
      end
    end

    it "fits the join's confirmation", :aggregate_failures do
      code = invitation_code_for(ada)
      system_sign_in_as(create(:user, name: "Olga"))

      [ 345, 361 ].each do |viewport|
        open_at(viewport, household_path, ready: "#invitation_code")
        within_narrow_frame do
          fill_in "Invitation code", with: code
          press(find_button("Join"))
          expect(page).to have_css(".c-confirm h1", text: "Join #{name}?")
          expect_to_fit(viewport, "the join's confirmation")
        end
      end
    end

    # The line is hidden below 640px (CollectionSwitch.md), so it is judged at the narrowest width that draws it with room.
    it "fits the line under the collection switch at 700px", :aggregate_failures do
      system_sign_in_as(ada)
      use_household_collection(ada)

      open_at(700, collection_path, ready: ".c-scope__note")
      within_narrow_frame do
        expect(page).to have_css(".c-scope__note", text: name)
        expect_to_fit(700, "the collection page")
      end
    end
  end
end

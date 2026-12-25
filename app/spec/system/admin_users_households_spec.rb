require "rails_helper"

# Spec 131 AC-1.9: the admin users page and a user's delete confirmation hold names of up to 100 characters with no space.
# Firefox won't open a window narrower than 500px, so each width is a frame (spec/support/narrow_frame.rb).
RSpec.describe "Households on the admin users page, with long names", type: :system do
  let(:owner) { create(:user, name: "O" * 100) }
  let(:member) { join_household(create(:user, name: "M" * 100), of: owner) }
  let(:alone) { create(:user, name: "L" * 100) }

  before do
    [ member, owner, alone ].each { it.membership.reload.household.update!(name: "H" * 100) }
    create(:lot, account: household_collection_of(owner), quantity: 1204)
    system_sign_in_as(create(:admin, name: "Ann"))
  end

  it "never scrolls sideways, on a phone or a wide screen (AC-1.9)", :aggregate_failures do
    widths = { admin_users_path => [ 360, 375, 700, 820, 1280 ], new_admin_user_deletion_path(alone) => [ 360, 375 ],
               new_admin_user_deletion_path(member) => [ 360, 375 ] }
    widths.each do |path, widths_of_path|
      widths_of_path.each do |width|
        expect(open_in_narrow_frame(path, width:, ready: "main")).to eq([ width, true ]), "#{path} scrolls sideways at #{width}px"
      end
    end
  end

  # Five columns don't fit from 640 to 899px of container without breaking a word, so the users table keeps its narrow
  # layout there; the Households table's three do.
  it "puts a user's facts under their name at 820px, and keeps the Households table's columns", :aggregate_failures do
    open_in_narrow_frame(admin_users_path, width: 820, ready: "main")

    within_narrow_frame do
      expect(page).to have_css(".c-admin__users .c-table__sub", count: 4)
      expect(page).to have_no_css(".c-admin__users th", text: "Household")
      expect(page).to have_css(".c-admin__households th", text: "Members")
    end
  end

  # The menu of the last row opens over the section under the table.
  it "opens the last user's menu above the Households table" do
    visit admin_users_path
    find(".c-admin__users tbody tr:last-child summary").click
    within(".c-admin__users tbody tr:last-child") { click_link "Delete…" }

    expect(page).to have_css("h1", text: "can't be deleted yet")
  end

  # Someone joins after the confirmation is drawn, so the delete is refused, and leaves again before the refusal is worded.
  it "fits the alert of a household that changed under a refused delete at 360px (#577)", :aggregate_failures do
    open_in_narrow_frame(new_admin_user_deletion_path(alone), width: 360, ready: "main")
    sam = join_household(create(:user), of: alone)
    allow(User).to receive(:find).and_wrap_original do |find, *args|
      find.call(*args).tap do |user|
        allow(user).to receive(:destroy).and_wrap_original do |destroy|
          destroy.call.tap { Household::Leaving.new(user: User.find_by!(id: sam.id)).leave! }
        end
      end
    end

    within_narrow_frame do
      click_button "Delete #{alone.name}"

      expect(page).to have_css(".c-status__message--alert", text: "#{"H" * 100} changed just now, so nothing was deleted. Try again.")
    end
    expect(narrow_frame_fits?).to be(true)
  end

  it "shows each listed household's name, members and copies at 360px (AC-1.9)", :aggregate_failures do
    open_in_narrow_frame(admin_users_path, width: 360, ready: "main")

    within_narrow_frame do
      row = find(".c-admin__households tbody tr")
      expect(row).to have_text("H" * 100)
      expect(row).to have_css(".c-table__sub", text: "#{owner.name} and #{member.name}")
      expect(row).to have_css("td.is-num", text: "1,204")
    end
  end
end

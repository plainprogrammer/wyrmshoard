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
    widths = { admin_users_path => [ 360, 375, 700, 1280 ], new_admin_user_deletion_path(alone) => [ 360, 375 ],
               new_admin_user_deletion_path(member) => [ 360, 375 ] }
    widths.each do |path, widths_of_path|
      widths_of_path.each do |width|
        expect(open_in_narrow_frame(path, width:, ready: "main")).to eq([ width, true ]), "#{path} scrolls sideways at #{width}px"
      end
    end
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

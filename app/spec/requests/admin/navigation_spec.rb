require "rails_helper"

# Spec 015 AC-7.3 and spec 132 AC-1.1: admins find the catalog, price refreshes and jobs pages where they find user administration. More also holds "Add by
# number" after the export and the import, which the avatar menu doesn't (spec 026, superseding spec 022 decision 6), and Locations before the export (spec 029).
# Wishlist follows Locations on More (spec 110); Currency follows it there and the import in the avatar menu (spec 038 AC-1.1).
# Household is between Wishlist and Currency on More and first in the avatar menu (spec 120 decision 13).
RSpec.describe "Admin navigation", type: :request do
  def links(selector) = Nokogiri::HTML5(response.body).css("#{selector} a").map { |link| [ link.text.squish, link["href"] ] }

  it "links Price refreshes for an admin, after Catalog, on the More page and in the avatar menu", :aggregate_failures do
    sign_in_as(create(:admin))

    get more_path

    menu = [ [ "Export collection", collection_export_path(kind: "personal") ], [ "Import collection", new_collection_import_preview_path ] ]
    currency = [ "Currency", edit_currency_path ]
    household = [ "Household", household_path ]
    admin = [ [ "Users and sign-up", admin_users_path ], [ "Catalog", admin_catalog_path ], [ "Price refreshes", admin_price_refreshes_path ], [ "Jobs", admin_jobs_path ] ]
    expect(links(".c-more")).to eq([ [ "Locations", locations_path ], [ "Wishlist", wishes_path ], household, currency, *menu, [ "Add by number", collection_number_entry_path ], *admin ])
    expect(links(".c-appbar .c-menu__list")).to eq([ household, *menu, currency, *admin ])
  end

  it "shows a member the export, the import and Add by number, no admin link", :aggregate_failures do
    sign_in_as(create(:user))

    get more_path

    menu = [ [ "Export collection", collection_export_path(kind: "personal") ], [ "Import collection", new_collection_import_preview_path ] ]
    currency = [ "Currency", edit_currency_path ]
    household = [ "Household", household_path ]
    expect(links(".c-more")).to eq([ [ "Locations", locations_path ], [ "Wishlist", wishes_path ], household, currency, *menu, [ "Add by number", collection_number_entry_path ] ])
    expect(links(".c-appbar .c-menu__list")).to eq([ household, *menu, currency ])
  end
end

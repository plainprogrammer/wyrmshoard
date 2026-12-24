require "rails_helper"

# Spec 117 in headless Firefox.
RSpec.describe "Got it", type: :system do
  include DesignSystemProbe

  let(:user) { create(:user) }
  let(:account) { user.account }

  def card(name = "Sol Ring") = create(:catalog_identity, name:)

  def printing(identity, set: create(:catalog_set, code: "c21"), number: "263", **attributes)
    entry = create(:catalog_entry, identity:, name: identity.name, set:, number:, **attributes)
    create(:mtg_printing, finishes: %w[nonfoil foil], entry:).entry
  end

  it "writes the form's read-only Printing in the mono face", :aggregate_failures do
    wish = create(:wish, account:, entry: printing(card), finish: "foil")
    system_sign_in_as(user)
    visit new_wish_acquisition_path(wish)

    expect(page).to have_css(".c-field__value .is-data", text: "C21 · 263")
    expect(computed(".c-field__value .is-data", "font-family").first).to include(mono_family)
  end
end

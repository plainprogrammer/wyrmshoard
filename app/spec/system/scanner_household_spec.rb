require "rails_helper"

# Spec 123 AC-5.4: a scanner left open in one tab after the session switched in another says so and writes nothing. The
# switch is made in the session's row, as another tab's would be, so the page under test is never reloaded.
RSpec.describe "A scanner drawn for one collection", type: :system do
  let(:member) { household_of_two.last }
  let(:sentence) { "Nothing was changed. This page was for your collection, and you're now in the household collection." }

  before do
    identity = create(:catalog_identity, name: "Lightning Bolt")
    create(:mtg_printing, finishes: %w[nonfoil foil],
      entry: create(:catalog_entry, identity:, name: "Lightning Bolt", set: create(:catalog_set, code: "mom", name: "March of the Machine"), number: "123"))
    create(:mtg_printing, entry: create(:catalog_entry, identity: create(:catalog_identity, name: "Lightning Blast"), name: "Lightning Blast"))
    Catalog::NameIndex.new("mtg").rebuild
    system_sign_in_as(member)
    visit scanner_path
    wait_for_scanner
  end

  # The centred card's panel (spec 088 decision 3).
  def card = ".c-scanpane__card:not([hidden])"

  def read_card(name: "Lightning Bolt", lines: [ "R 0123", "MOM • EN" ])
    pick_synthetic_photo(name:, lines:, input: ".c-scan__notice [data-card-reader-target=picker]")
    expect(page).to have_css("#{card} .c-scanpane__name", text: "Lightning", wait: 30)
  end

  it "says the sentence in the pane for a capture, and adds nothing", :aggregate_failures do
    use_household_collection(member)
    show_synthetic_card
    click_on "Capture"

    expect(page).to have_css("#status .c-status__message--alert", exact_text: sentence, wait: 30)
    expect(page).to have_no_css(".c-scanpane__add", visible: :all)
    expect(Lot.count).to eq(0)
  end

  it "says it for an add from a result drawn before the switch, and adds nothing", :aggregate_failures do
    show_synthetic_card
    click_on "Capture"
    expect(page).to have_css("#{card} .c-scanpane__add", wait: 30)
    use_household_collection(member)

    find("button[aria-label='Add Lightning Bolt MOM · 123 Foil']").click

    expect(page).to have_css("#status .c-status__message--alert", exact_text: sentence)
    expect(Lot.count).to eq(0)
    expect(Scanner::Sitting.count).to eq(0)
  end

  it "puts the sentence in the selection frame for \"All printings\", with no add button left", :aggregate_failures do
    show_synthetic_card(name: "Lightning", lines: [])
    click_on "Capture"
    expect(page).to have_css("#{card} a", text: "All printings", wait: 30)
    use_household_collection(member)

    within(card) { click_on "All printings" }

    expect(page).to have_css("#scanner_selection [role=alert]", exact_text: sentence)
    expect(page).to have_no_css(".c-scanpane__add, .c-scanpane__card", visible: :all)
    expect(page).to have_button("Scan again")
  end

  it "says it on the destination sheet and sets nothing", :aggregate_failures do
    use_household_collection(member)
    open_destination
    select "Near mint (NM)", from: "Condition"
    click_on "Set"

    expect(page).to have_css("#scanner_destination_status", exact_text: sentence)
    expect(Scanner::Sitting.count).to eq(0)
  end
end

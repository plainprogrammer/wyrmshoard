require "rails_helper"

# Spec 127 Stories 1 and 2 for Add by number and the scanner: in the household collection their lines, tags, result lines
# and refusals name it, in the words of spec 123 decision 14. The scanner's two running lines stay (decision 5); the own
# collection's sentences are pinned by the number entry and scanner specs.
RSpec.describe "The household collection's words on Add by number and the scanner", type: :request do
  let(:member) { household_of_two.last }
  let(:shared) { household_collection_of(member) }
  let(:set) { create(:catalog_set, code: "c21") }
  let!(:card) { import_printing(name: "House Card", set:, number: "263") }

  def html = Nokogiri::HTML5(response.body)
  def text(selector) = html.css(selector).map { it.text.squish }
  def stream = { "Accept" => "text/vnd.turbo-stream.html, text/html" }
  def streamed(target) = html.at_css("turbo-stream[target=#{target}] template").text.squish

  def work_in_the_household_collection
    sign_in_as(member)
    use_household_collection(member)
  end

  def add_number(number: "263", quantity: "1", finish: "nonfoil", location: nil, **extra)
    post collection_number_entry_lines_path, params: { type: "mtg", set: set.code, language: "en", **drawn_for_household, **extra,
      line: { number:, quantity:, finish:, location:, line_key: SecureRandom.hex(16) }.compact }
  end

  def show_number_entry = get(collection_number_entry_path(type: "mtg", set: set.code, language: "en"))

  def undo_newest_line(**extra)
    post collection_number_entry_line_undo_path(shared.number_entry(member).kept_lines.first),
      params: { type: "mtg", set: set.code, language: "en", **drawn_for_household, **extra }
  end

  def scan(reading_key: SecureRandom.hex(16))
    post scanner_sitting_entries_path, params: { entry: { printing: card.external_key, finish: "nonfoil", reading_key: }, **drawn_for_household },
      headers: stream
  end

  def undo_newest_scan
    post scanner_sitting_entry_undo_path(shared.scanner_sitting(member).entries.order(:id).last), params: drawn_for_household, headers: stream
  end

  def undo_labels = html.css("main li button, main li input[type=submit]").map { it["aria-label"] }

  it "names the household on number-entry lines, their Undo names and Changed tags (AC-1.6)", :aggregate_failures do
    work_in_the_household_collection
    add_number
    add_number(quantity: "2", to: "wishlist")
    show_number_entry

    expect(text("main li .c-list__meta").first).to end_with("· on the household wishlist")
    expect(undo_labels).to eq([ "Undo 2 × House Card (C21 · 263, Nonfoil) on the household wishlist", "Undo 1 × House Card (C21 · 263, Nonfoil)" ])

    shared.lots.destroy_all
    shared.wishes.destroy_all
    show_number_entry

    expect(text("main li .c-tag")).to eq([ "Changed in the household wishlist", "Changed in the household collection" ])
  end

  it "names the household in the number-entry result lines, placed and wished (AC-2.1)", :aggregate_failures do
    work_in_the_household_collection
    add_number(quantity: "2")
    expect(flash[:notice]).to eq("Added 2 × House Card (C21 · 263, Nonfoil) to the household collection.")

    add_number(location: create(:location, account: shared, name: "Binder").id.to_s)
    expect(flash[:notice]).to eq("Added 1 × House Card (C21 · 263, Nonfoil) in Binder to the household collection.")

    create(:wish, account: shared, entry: card, finish: "nonfoil", quantity: 2)
    add_number(to: "wishlist")
    expect(flash[:notice]).to eq("Added 1 × House Card (C21 · 263, Nonfoil) to the household wishlist. The household now wants 3.")
  end

  it "names the household in both number-entry Undo lines (AC-2.1)", :aggregate_failures do
    work_in_the_household_collection
    add_number(quantity: "2")
    undo_newest_line
    expect(flash[:notice]).to eq("Undid 2 × House Card in the household collection.")

    create(:wish, account: shared, entry: card, finish: "nonfoil", quantity: 2)
    add_number(to: "wishlist")
    undo_newest_line(to: "wishlist")
    expect(flash[:notice]).to eq("Undid 1 × House Card from the household wishlist. The household now wants 2.")
  end

  it "names the household in the number-entry refusals (AC-2.2)", :aggregate_failures do
    work_in_the_household_collection
    add_number
    shared.lots.destroy_all
    undo_newest_line
    expect(text(".c-status__message--alert")).to include("Those copies have changed in the household collection, so they can't be undone here.")

    add_number(to: "wishlist")
    shared.wishes.destroy_all
    undo_newest_line(to: "wishlist")
    expect(text(".c-status__message--alert")).to include("That wish has changed, so this can't be undone here.")

    import_printing(name: "Frog Token", set:, number: "5", kind: "token")
    add_number(number: "5", to: "wishlist")
    expect(text("#line_number_error")).to eq([ "Frog Token isn't a card, so it can't go on the household wishlist." ])
  end

  it "names the household on the scanner's changed entry and its refusals (AC-1.6, AC-2.2)", :aggregate_failures do
    work_in_the_household_collection
    reading_key = SecureRandom.hex(16)
    scan(reading_key:)
    shared.lots.destroy_all
    get scanner_path
    expect(text("#scanner_sitting .c-tag")).to eq([ "Changed in the household collection" ])

    scan(reading_key:)
    expect(streamed("status")).to eq("You added this card, and it has since changed in the household collection.")

    undo_newest_scan
    expect(streamed("scanner_list_status")).to eq("That copy has changed in the household collection, so it can't be undone here.")
  end

  it "names the household on the scanner's Undo and leaves its running lines (AC-2.1)", :aggregate_failures do
    work_in_the_household_collection
    scan
    expect(streamed("scanner_added_text")).to eq("Added House Card C21 · 263, nonfoil")

    patch scanner_sitting_path, params: { sitting: { condition: "" }, **drawn_for_household }, headers: stream
    expect(streamed("scanner_destination_status")).to eq("Cards you scan now: condition not specified.")

    undo_newest_scan
    expect(streamed("scanner_list_status")).to eq("Removed 1 × House Card (C21 · 263, Nonfoil) from the household collection.")
  end

  it "names the household on the sitting's end page and summary (AC-1.6, AC-2.1)", :aggregate_failures do
    work_in_the_household_collection
    scan
    get new_scanner_sitting_ending_path

    expect(text(".c-confirm p").sole).to eq("You added 1 card to the household collection in this sitting. " \
      "They stay in the household collection; the list of adds and its Undo buttons go.")

    post scanner_sitting_ending_path, params: drawn_for_household
    follow_redirect!

    expect(text("#scanner_added_text")).to eq([ "Added 1 card to the household collection in this sitting." ])
    expect(text("#scanner_added_action a")).to eq([ "Open the household collection" ])
  end

  it "keeps the sitting's words when the session switches before the scanner page (AC-2.1)", :aggregate_failures do
    work_in_the_household_collection
    scan
    post scanner_sitting_ending_path, params: drawn_for_household
    use_own_collection(member)
    get scanner_path

    expect(text("#scanner_added_text")).to eq([ "Added 1 card to the household collection in this sitting." ])
    expect(text("#scanner_added_action a")).to eq([ "Open your collection" ])
  end

  # A flash as a request before an upgrade left it, written into the session cookie: no request of this build keeps one.
  def keep_in_the_flash(values)
    jar = ActionDispatch::TestRequest.create(Rails.application.env_config.dup).cookie_jar
    key = Rails.application.config.session_options.fetch(:key)
    jar.encrypted[key] = { value: { "session_id" => SecureRandom.hex(16), "flash" => { "discard" => [], "flashes" => values } } }
    cookies[key] = jar[key]
  end

  # A sitting ended just before an upgrade left its count, not its sentence: it reads as that release wrote it, which named
  # no collection.
  it "words a sitting's count kept from before the upgrade as it was worded then", :aggregate_failures do
    work_in_the_household_collection

    keep_in_the_flash("sitting_summary" => 3)
    get scanner_path

    expect(text("#scanner_added_text")).to eq([ "Added 3 cards in this sitting." ])

    keep_in_the_flash("sitting_summary" => 1)
    get scanner_path

    expect(text("#scanner_added_text")).to eq([ "Added 1 card in this sitting." ])
  end

  it "says a gone location in the household's words (AC-2.2)", :aggregate_failures do
    work_in_the_household_collection
    gone = "That location isn't one of the household collection's any more. Choose again."
    create(:location, account: shared, name: "Binder")

    patch scanner_sitting_path, params: { sitting: { location_id: "999999" }, **drawn_for_household }, headers: stream
    expect(streamed("scanner_destination_status")).to eq(gone)

    add_number(location: "999999")
    expect(text("#line_location_error")).to eq([ gone ])

    shared.locations.destroy_all # with no place left there is no field, and the sentence still shows (#589)
    add_number(location: "999999")
    expect(text("#line_location_error")).to eq([ gone ])
    expect(html.at_css("select#line_location")).to be_nil
  end
end

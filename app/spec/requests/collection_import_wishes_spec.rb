require "rails_helper"

# Spec 116 Stories 2 and 3: what the preview shows of a file's wishes, the confirmation and the notice.
RSpec.describe "Importing wishes", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }

  def html = Nokogiri::HTML5(response.body)
  def preview(data) = post(collection_import_preview_path, params: { export_file: import_upload_file(data) })
  def file(*wishes, **fields) = import_file_v5(user, [], wishes:, **fields)
  def apply(confirm: false) = post(collection_import_path, params: { fingerprint: account.reload.import_upload.fingerprint, confirm_removal: (confirm ? "1" : nil) }.compact)
  def card(name = "Serra Angel") = create(:catalog_identity, name:)
  def stats = html.css("#wishes .c-stat").to_h { [ it.at_css("dt").text, it.at_css("dd").text ] }
  # Every column of every wish, `updated_at` among them.
  def rows = Wish.order(:id).map(&:attributes)

  def counts(added: 0, changed: 0, unchanged: 0, removed: 0)
    { "Wishes added" => added.to_s, "Wishes changed" => changed.to_s, "Wishes unchanged" => unchanged.to_s, "Wishes removed" => removed.to_s }
  end

  def listed(selector)
    html.css(selector).map { |item| [ item.at_css("span").children.first.text.strip, item.at_css(".c-list__meta").text, item.at_css(".c-list__end")&.text ] }
  end

  before { sign_in_as(user) }

  it "shows the wish counts for a version 5 file and writes nothing but the upload", :aggregate_failures do
    preview(file(import_wish(card), import_wish(import_printing, finish: "foil")))

    expect(response).to have_http_status(:ok)
    expect(html.at_css("#wishes h2").text).to eq("Wishes")
    expect(stats).to eq(counts(added: 2))
    expect(html.at_css("#wishes_note")).to be_nil
    expect(html.at_css("#removed_wishes")).to be_nil
    expect([ Wish.count, account.reload.import_upload.present? ]).to eq([ 0, true ])
  end

  it "lists removed wishes as the Wishlist names them", :aggregate_failures do
    set = create(:catalog_set, code: "set")
    english = import_printing(set:, number: "7", name: "Shock")
    german = import_printing(set:, number: "8", name: "Lightning Bolt", language: "de")
    german.update!(localized_name: "Blitzschlag")
    create(:wish, account:, identity: card("Abrade"), finish: "foil", quantity: 1_200)
    create(:wish, account:, entry: english)
    create(:wish, account:, entry: german, finish: "nonfoil", quantity: 2)

    preview(file)

    expect(stats).to eq(counts(removed: 3))
    expect(listed("#removed_wishes li")).to eq([
      [ "Abrade", "Any printing · Foil", "×1,200" ],
      [ "Blitzschlag", "SET · 8 · DE · Nonfoil", "×2" ],
      [ "Shock", "SET · 7 · EN · Any finish", "×1" ]
    ])
    expect(html.at_css("#wishes .c-import__more")).to be_nil
  end

  it "lists the first removed wishes and counts the rest", :aggregate_failures do
    stub_const("CollectionImport::LIST_LIMIT", 2)
    %w[Abrade Opt Shock].each { create(:wish, account:, identity: card(it)) }

    preview(file)

    expect(html.css("#removed_wishes li").size).to eq(2)
    expect(html.at_css("#wishes .c-import__more").text).to eq("and 1 more")
  end

  it "says wishes would stay for a file of versions 1 to 4, with no counts", :aggregate_failures do
    create(:wish, account:, identity: card)
    files = [ import_file(user, []), import_file_v2(user, []), import_file_v3(user, []), import_file_v4(user, []) ]

    files.each do |data|
      preview(data)

      expect(html.at_css("#wishes_note")&.text).to eq("This file was written before wishes were part of an export, so your wishes would stay."), data["format_version"].to_s
      expect(html.at_css("#wishes")).to be_nil
      expect(response.body).not_to include("Wishes removed")
    end
  end

  it "answers 409 with a fresh preview when a wish changed after the preview", :aggregate_failures do
    held = create(:wish, account:, identity: card)
    preview(file(import_wish(held.identity, quantity: 3)))
    held.update!(note: "new")
    before = rows

    apply

    expect(response).to have_http_status(:conflict)
    expect(stats).to eq(counts(changed: 1))
    expect(rows).to eq(before)
  end

  it "lists problem wishes, counts them in the total and offers no apply", :aggregate_failures do
    entry = import_printing(set: create(:catalog_set, code: "set"), number: "7")
    gone = import_wish(card("<b>Bold</b>")).tap { it["identity"]["source_id"] = "gone" }
    lot = import_row(entry, location: nil).merge("quantity" => 0)

    preview(import_file_v5(user, [ lot ], wishes: [ gone, import_wish(entry, finish: "foil").merge("quantity" => 0), import_wish(card("Opt")) ]))

    expect(response).to have_http_status(:ok)
    expect(html.at_css(".c-status__message--alert").text).to include("This file can't be applied: 3 rows have problems.")
    expect(html.css("#problem_wishes .c-import__number").map(&:text)).to eq([ "Wish 1", "Wish 2" ])
    expect(html.css("#problem_wishes .c-list__meta").map(&:text)).to eq([ "Any printing · Any finish", "SET · 7 · EN · Foil" ])
    expect(html.css("#problem_wishes .c-import__reasons p").map(&:text)).to eq([ "Not in this instance's catalog", "quantity isn't valid" ])
    expect(html.css("#wish_problem_counts li").map { it.css("span").map(&:text) })
      .to eq([ [ "Not in this instance's catalog", "1 row" ], [ "quantity isn't valid", "1 row" ] ])
    expect([ response.body.include?("&lt;b&gt;Bold&lt;/b&gt;"), response.body.include?("<b>Bold</b>") ]).to eq([ true, false ])
    expect(html.css("h2").map(&:text)).to include("Wishes with problems")
    expect(html.at_css("input[type=submit][value='Apply import']")).to be_nil
    expect(account.reload.import_upload).to be_nil
  end

  it "shows \"Any printing\" for a problem wish only when the file writes its entry as null", :aggregate_failures do
    wish = import_wish(card, finish: "foil").merge("quantity" => 0)

    preview(file(5, wish.merge("entry" => "abc"), wish.except("entry"), wish))

    expect(html.css("#problem_wishes .c-list__meta").map(&:text)).to eq([ "", "Foil", "Foil", "Any printing · Foil" ])
  end

  it "lists the first problem wishes and counts the rest" do
    stub_const("CollectionImport::LIST_LIMIT", 2)

    preview(file(1, 2, 3))

    expect([ html.css("#problem_wishes > li").size, html.css(".c-import__more").map(&:text) ]).to eq([ 2, [ "and 1 more" ] ])
  end

  it "asks \"I understand this removes 2 wishes\" and answers 422 unchecked, writing nothing", :aggregate_failures do
    create(:wish, account:, identity: card)
    create(:wish, account:, identity: card("Opt"))
    preview(file)
    before = rows

    expect(html.at_css("label.c-check").text.strip).to eq("I understand this removes 2 wishes")
    expect(html.css(".c-import__note").map(&:text)).to include(start_with("Applying removes 2 wishes and can't be undone."))
    apply

    expect(response).to have_http_status(:unprocessable_content)
    expect(rows).to eq(before)
  end

  it "names the wishes after the lots and proxies in the confirmation" do
    deck = create(:deck, account:, name: "Izzet Tempo")
    create(:deck_proxy, zone: deck.zone("main"), account:, entry: import_printing, quantity: 1)
    create(:lot, account:, entry: import_printing, quantity: 2)
    create(:wish, account:, identity: card)

    preview(file(decks: [ "Izzet Tempo" ]))

    expect(html.at_css("label.c-check").text.strip).to eq("I understand this removes 1 lot, 1 proxy and 1 wish")
  end

  it "says \"2 wishes added, 1 changed, 1 removed\" in the notice, after proxies and before the currency", :aggregate_failures do
    entry = import_printing
    changed = create(:wish, account:, identity: card)
    create(:wish, account:, identity: card("Duress"))
    proxy = { "deck" => "Izzet Tempo", "zone" => "main", "entry" => import_entry(entry), "finish" => nil, "quantity" => 1 }
    preview(file(import_wish(changed.identity, quantity: 2), import_wish(card("Opt")), import_wish(entry), decks: [ "Izzet Tempo" ], proxies: [ proxy ], currency: "EUR"))

    apply(confirm: true)

    expect(response).to redirect_to(collection_path)
    expect(flash[:notice]).to eq("Imported: 0 lots added, 0 changed, 0 removed; 1 deck added; 1 proxy added; " \
      "2 wishes added, 1 changed, 1 removed; prices now shown in EUR")
    expect(account.wishes.count).to eq(3)
  end

  it "says nothing of wishes in the notice when none changes" do
    held = held_wish(account, identity: card)
    preview(import_file_v5(user, [ import_row(import_printing, location: nil) ], wishes: [ import_wish(held.identity) ]))

    apply

    expect(flash[:notice]).to eq("Imported: 1 lot added, 0 changed, 0 removed")
  end

  it "shows the catalog-not-loaded notice for a wish's catalog" do
    preview(file(import_wish(card)))

    expect(html.at_css("#catalog_not_loaded")).to be_present
  end

  it "keeps another account's wishes out of the page and the apply", :aggregate_failures do
    other = create(:user)
    elsewhere = create(:wish, account: other.account, identity: card("Elsewhere"), note: "theirs")
    create(:wish, account:, identity: card("Opt"))

    preview(file)
    expect(listed("#removed_wishes li").map(&:first)).to eq([ "Opt" ])
    expect(response.body).not_to include("Elsewhere")

    apply(confirm: true)

    expect([ account.wishes.count, other.account.wishes.pluck(:id, :note) ]).to eq([ 0, [ [ elsewhere.id, "theirs" ] ] ])
  end
end

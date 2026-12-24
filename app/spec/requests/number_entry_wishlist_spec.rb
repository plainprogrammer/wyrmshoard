require "rails_helper"

# Spec 118: a line of number entry that goes to the wish list, through the pages.
RSpec.describe "Number entry to the wish list", type: :request do
  let(:user) { create(:user) }
  let(:account) { user.account }
  let(:mh3) { create(:catalog_set, code: "mh3", name: "Modern Horizons 3", released_on: Date.new(2024, 6, 14)) }
  let(:page_params) { { type: "mtg", set: "mh3", language: "en" } }

  def printing(number, name = "Card #{number}", set: mh3, finishes: %w[nonfoil foil], **attributes)
    entry = create(:catalog_entry, set:, number:, identity: create(:catalog_identity, name:), name:, **attributes)
    create(:mtg_printing, entry:, finishes:) if finishes
    entry
  end

  def add(number, to: "wishlist", quantity: "1", finish: nil, line_key: SecureRandom.hex(16), pick: nil, location: nil, **context)
    post collection_number_entry_lines_path,
      params: { **page_params, to:, **context, line: { number:, quantity:, finish:, line_key:, pick:, location: }.compact }.compact
  end

  def undo(line, to: "wishlist") = post(collection_number_entry_line_undo_path(line), params: { **page_params, to: }.compact)

  def wish_for(entry, **attributes) = create(:wish, account:, entry:, finish: "nonfoil", **attributes)

  def last_line = NumberEntry::Line.order(:id).last

  def written = [ Lot.count, Wish.count, NumberEntry::Line.count ]

  def html = response.parsed_body
  def field_errors = html.css(".c-field__error").map { it.text.strip }
  def choices = html.css(".c-numentry__destination [role=group] button").map { [ it.text, it["aria-pressed"] ] }
  def collection_chosen = [ [ "Collection", "true" ], [ "Wishlist", "false" ] ]
  def wishlist_chosen = [ [ "Collection", "false" ], [ "Wishlist", "true" ] ]

  # What a browser sends for a form on the page: its hidden fields, its typed values and each select's chosen option.
  def fields(form)
    form.css("input[name]:not([type=submit]), select[name]").to_h do |field|
      chosen = field.at_css("option[selected]") || field.at_css("option") if field.name == "select"
      [ field["name"], (chosen || field)["value"].to_s ]
    end
  end

  def hidden(form) = form.css("input[type=hidden][name]").to_h { [ it["name"], it["value"] ] }

  # One full page load, as a browser without scripting makes it: the form sent, then any redirect followed.
  def submit(form, with = {})
    public_send(form["method"], form["action"], params: fields(form).merge(with))
    follow_redirect! if response.redirect?
  end

  before { sign_in_as(user) }

  describe "the destination control (spec 118 Story 1)" do
    it "offers Add to with Collection pressed (AC-1.1, AC-1.5)", :aggregate_failures do
      printing("47")
      [ {}, { to: "bogus" }, { to: [ "wishlist" ] } ].each do |to|
        [ to, { **page_params, **to } ].each do |params|
          get collection_number_entry_path(**params)
          expect(response).to have_http_status(:ok), params.inspect
          expect(choices).to eq(collection_chosen), params.inspect
          expect(html.at_css(".c-numentry > :first-child")["class"]).to eq("c-numentry__destination")
        end
      end
      expect(html.at_css(".c-numentry__destination .c-field__label").text).to eq("Add to")
      get collection_number_entry_path
      expect(html.at_css("#number_entry_set")["autofocus"]).to be_present
    end

    it "carries the page's choices on the line form, and none on the set form (decision 1)", :aggregate_failures do
      printing("47")
      box = create(:location, account:, name: "Long box")
      get collection_number_entry_path(**page_params, finish: "foil", location: box.id, to: "wishlist")
      form = html.at_css(".c-numentry__destination")
      expect(form["method"]).to eq("get")
      expect(hidden(form)).to eq("type" => "mtg", "set" => "mh3", "language" => "en", "finish" => "foil", "location" => box.id.to_s)
      expect(form.css("button").map { [ it["name"], it["value"] ] }).to eq([ [ nil, nil ], [ "to", "wishlist" ] ])
      expect(choices).to eq(wishlist_chosen)
      get collection_number_entry_path(to: "wishlist")
      expect(choices).to eq(wishlist_chosen)
      expect(hidden(html.at_css(".c-numentry__destination"))).to be_empty
    end

    it "shows no control where there is no form" do
      get collection_number_entry_path
      expect(response.body).not_to include("c-numentry__destination")
    end

    it "the choice buttons keep the wish list (AC-1.3, AC-2.10)", :aggregate_failures do
      printing("049", "Frog A")
      printing("49", "Frog B")
      add("0049")
      expect(response).to have_http_status(:unprocessable_content)
      forms = html.css(".c-numentry__choice form")
      expect(forms.size).to eq(2)
      expect(forms.map { hidden(it)["to"] }).to eq(%w[wishlist wishlist])
      expect(hidden(html.at_css(".c-numentry__line"))["to"]).to eq("wishlist")
      expect(choices).to eq(wishlist_chosen)
    end

    it "keeps the wish list through the page (AC-1.2, AC-1.3, AC-1.4)", :aggregate_failures do
      printing("47")
      printing("47", language: "ja")
      box = create(:location, account:, name: "Long box")
      add("47")
      get collection_number_entry_path(**page_params, location: box.id, to: "wishlist")
      expect([ ".c-numentry__language", ".c-numentry__line", "#number_entry_list li form" ].map { hidden(html.at_css(it))["to"] })
        .to eq(%w[wishlist wishlist wishlist])
      expect(html.at_css(".c-numentry__set a").then { [ it.text, it["href"] ] }).to eq([ "Change set", collection_number_entry_path(to: "wishlist") ])
      expect(html.at_css("#line_location")).to be_nil
      expect(hidden(html.at_css(".c-numentry__line"))["line[location]"]).to eq(box.id.to_s)

      get collection_number_entry_path(**page_params, to: "wishlist")
      expect(hidden(html.at_css(".c-numentry__line"))).not_to have_key("line[location]")
    end

    it "keeps the wish list from the set form to the set (AC-1.3)", :aggregate_failures do
      printing("47")
      get collection_number_entry_path(to: "wishlist")
      expect(hidden(html.at_css("form.c-form"))).to eq("to" => "wishlist")
      get collection_number_entry_path(set: "MH3", to: "wishlist")
      expect(response).to redirect_to(collection_number_entry_path(**page_params, to: "wishlist"))
    end

    it "keeps the wish list on the set form after an unmatched set name (AC-1.3)", :aggregate_failures do
      printing("47")
      get collection_number_entry_path(set: "zzz", to: "wishlist")
      expect(field_errors).to eq([ "No set matches “zzz”. Type a set code or choose a set from the list." ])
      expect(hidden(html.at_css("form.c-form"))).to eq("to" => "wishlist")
      expect(choices).to eq(wishlist_chosen)
    end

    it "adds nothing to the page for the collection (decision 2)", :aggregate_failures do
      printing("47")
      add("47", to: nil)
      follow_redirect!
      expect(html.css("input[name=to]")).to be_empty
      expect(html.at_css(".c-numentry__set a")["href"]).to eq(collection_number_entry_path)
      expect(response.body).not_to include("on your wishlist", "Changed in your wishlist")
    end

    it "works without scripting (AC-1.6)", :aggregate_failures do
      printing("47", "Psychic Frog")
      get collection_number_entry_path
      form = html.at_css(".c-numentry__destination")
      submit(form, "to" => form.css("button").find { it.text == "Wishlist" }["value"])
      expect(choices).to eq(wishlist_chosen)
      submit(html.at_css("form.c-form"), "set" => "MH3")
      expect(choices).to eq(wishlist_chosen)
      submit(html.at_css(".c-numentry__line"), "line[number]" => "47")
      expect(response.body).to include("Added 1 × Psychic Frog (MH3 · 47, Nonfoil) to your wishlist.")
      expect(account.wishes.sole.quantity).to eq(1)
      submit(html.at_css("#number_entry_list li form"))
      expect(response.body).to include("Undid 1 × Psychic Frog from your wishlist.")
      expect(account.wishes).to be_empty
      expect(choices).to eq(wishlist_chosen)
    end
  end

  describe "the list with wish lines (spec 118 AC-3.4, AC-3.7)" do
    def rows = html.css("#number_entry_list li").map { it.text.squish }
    def undo_names = html.css("#number_entry_list li button").map { it["aria-label"] }

    it "marks wish lines among the collection lines, with either destination chosen", :aggregate_failures do
      printing("12", "Flare")
      printing("47", "Psychic Frog")
      add("12", to: nil)
      add("47")

      [ nil, "wishlist" ].each do |to|
        get collection_number_entry_path(**page_params, to:)
        expect(html.at_css("#number_entry_list h2").text).to eq("This list: 2 lines, 2 cards")
        expect(rows.first).to include("Psychic Frog", "Nonfoil · on your wishlist")
        expect(rows.last).not_to include("on your wishlist")
        expect(undo_names).to eq([ "Undo 1 × Psychic Frog (MH3 · 47, Nonfoil) on your wishlist", "Undo 1 × Flare (MH3 · 12, Nonfoil)" ])
      end
    end

    it "says a removed wish's line has changed in your wishlist (AC-3.4)", :aggregate_failures do
      printing("12", "Flare")
      printing("47", "Psychic Frog")
      add("12", to: nil)
      add("47")
      account.wishes.sole.destroy!
      get collection_number_entry_path(**page_params)
      expect(rows.first).to include("on your wishlist", "Changed in your wishlist")
      expect(undo_names).to eq([ "Undo 1 × Flare (MH3 · 12, Nonfoil)" ])
      expect(response.body).not_to include("Changed in your collection")
    end
  end

  describe "adding a wish line (spec 118 Story 2)" do
    it "adds three numbers as three wishes (AC-2.1, AC-2.2)", :aggregate_failures do
      entries = [ printing("12", "Flare"), printing("47", "Psychic Frog"), printing("103", "Ocelot Pride") ]
      notices = [ [ "12", "1" ], [ "47", "2" ], [ "103", "1" ] ].map do |number, quantity|
        add(number, quantity:)
        expect(response).to redirect_to(collection_number_entry_path(**page_params, finish: "nonfoil", to: "wishlist"))
        flash[:notice]
      end
      expect(notices).to eq([ "Added 1 × Flare (MH3 · 12, Nonfoil) to your wishlist.",
        "Added 2 × Psychic Frog (MH3 · 47, Nonfoil) to your wishlist.", "Added 1 × Ocelot Pride (MH3 · 103, Nonfoil) to your wishlist." ])
      expect(account.wishes.order(:id).map { [ it.entry, it.finish, it.quantity, it.max_price_cents, it.note ] })
        .to eq(entries.zip([ 1, 2, 1 ]).map { |entry, quantity| [ entry, "nonfoil", quantity, nil, nil ] })
      expect(account.lots).to be_empty
    end

    it "says what is now wanted on a merge, also on a replay (AC-2.3, AC-2.9)", :aggregate_failures do
      wish = wish_for(printing("47", "Psychic Frog"), quantity: 2)
      2.times do
        add("47", line_key: "a" * 32)
        expect(flash[:notice]).to eq("Added 1 × Psychic Frog (MH3 · 47, Nonfoil) to your wishlist. You now want 3.")
      end
      expect(wish.reload.quantity).to eq(3)
      expect(NumberEntry::Line.count).to eq(1)
    end

    it "writes what is now wanted with its thousands separator" do
      wish_for(printing("47"), quantity: 1_000)
      add("47")
      expect(flash[:notice]).to end_with("to your wishlist. You now want 1,001.")
    end

    it "shows the wish cap as the alert (AC-2.8)", :aggregate_failures do
      wish = wish_for(printing("47"), quantity: 9_998)
      add("47", quantity: "2")
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("A wish can hold at most 9,999. You already want 9,998.")
      expect(response.body).not_to include("One lot can hold", "This list:")
      expect(wish.reload.quantity).to eq(9_998)
      expect(NumberEntry::Line.count).to eq(0)
    end

    it "refuses a card that isn't one (AC-2.6)", :aggregate_failures do
      printing("5", "Frog Token", kind: "token")
      add("5")
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.at_css("#line_number_error").text).to eq("Frog Token isn't a card, so it can't go on your wishlist.")
      expect(response.parsed_body.at_css("#line_number")["value"]).to eq("5")
      expect(written).to eq([ 0, 0, 0 ])
    end

    it "refuses what a collection line refuses (AC-2.7)", :aggregate_failures do
      printing("50", finishes: %w[nonfoil])
      quantity = "Quantity must be a whole number from 1 to 9,999"
      { { number: "999" } => "No card numbered 999 in Modern Horizons 3 (EN).",
        { number: "50", quantity: "0" } => quantity,
        { number: "50", quantity: "10000" } => quantity,
        { number: "50", finish: "foil" } => "Finish isn't available for this printing" }.each do |line, message|
        add(line.fetch(:number), **line.except(:number))
        expect(response).to have_http_status(:unprocessable_content), line.inspect
        expect(field_errors).to eq([ message ]), line.inspect
      end
      expect(written).to eq([ 0, 0, 0 ])
    end

    it "adds nothing for an empty number and says nothing (AC-2.7)", :aggregate_failures do
      printing("50")
      add("  ")
      expect(response).to have_http_status(:unprocessable_content)
      expect(field_errors).to be_empty
      expect(html.at_css("#status").text.strip).to be_empty
      expect(written).to eq([ 0, 0, 0 ])
    end

    it "the chosen match becomes the wish (AC-2.10)", :aggregate_failures do
      one = printing("049", "Frog A")
      printing("49", "Frog B")
      add("0049", quantity: "2")
      expect(response).to have_http_status(:unprocessable_content)
      add("0049", quantity: "2", pick: one.external_key)
      expect(response).to redirect_to(collection_number_entry_path(**page_params, finish: "nonfoil", to: "wishlist"))
      expect(account.wishes.sole).to have_attributes(entry: one, quantity: 2)
      expect(account.lots).to be_empty
    end

    it "adds with a location that has since been removed (AC-1.8)", :aggregate_failures do
      printing("47")
      add("47", location: "0")
      expect(response).to redirect_to(collection_number_entry_path(**page_params, finish: "nonfoil", location: "0", to: "wishlist"))
      expect(account.wishes.sole.quantity).to eq(1)
    end

    it "reads any other to as the collection (AC-1.5)", :aggregate_failures do
      printing("47")
      add("47", to: "bogus")
      expect(response).to redirect_to(collection_number_entry_path(**page_params, finish: "nonfoil"))
      expect(flash[:notice]).to end_with("to your collection.")
      expect(written).to eq([ 1, 0, 1 ])
    end

    it "runs the same queries for a list of 1 and of 20 (NFR Performance)", :aggregate_failures do
      printing("1")
      add("1") # opens the list and the wish, so both measured posts merge
      post_of_one = count_queries { add("1") }
      NumberEntry::Line.order(:id).first.destroy!
      page_of_one = count_queries { get collection_number_entry_path(**page_params, to: "wishlist") }
      2.upto(20) do |number|
        printing(number.to_s)
        add(number.to_s)
      end
      expect(NumberEntry::Line.count).to eq(20)
      expect(count_queries { get collection_number_entry_path(**page_params, to: "wishlist") }).to eq(page_of_one)
      expect(count_queries { add("1") }).to eq(post_of_one)
    end

    it "an import apply ends the list and keeps the wishes (decision 8)", :aggregate_failures do
      entry = printing("47")
      add("47")
      lot = { "entry" => { "collectible_type" => entry.collectible_type, "source_id" => entry.external_key, "name" => entry.name,
                           "set_code" => entry.set.code, "collector_number" => entry.number, "language" => entry.language },
              "quantity" => 2, "finish" => "foil", "condition" => nil, "price_paid" => nil, "location" => nil,
              "added_at" => "2026-11-01T10:00:00Z", "changed_at" => "2026-11-01T10:00:00Z" }
      data = CollectionExport.new(account:, at: Time.utc(2026, 11, 11)).to_h.merge("lots" => [ lot ])
      post collection_import_preview_path, params: { export_file: import_upload_file(JSON.generate(data)) }
      post collection_import_path, params: { fingerprint: account.reload.import_upload.fingerprint }
      expect(response).to redirect_to(collection_path)
      expect(account.reload.number_entry).to be_nil
      expect(account.wishes.sole).to have_attributes(entry:, quantity: 1)
    end

    it "a retired printing's line can still be undone", :aggregate_failures do
      entry = printing("47", "Psychic Frog")
      add("47")
      entry.update!(retired_at: 1.day.ago)
      undo(last_line)
      expect(flash[:notice]).to eq("Undid 1 × Psychic Frog from your wishlist.")
      expect(account.wishes).to be_empty
    end
  end

  describe "taking a wish line back (spec 118 Story 3)" do
    it "undo answers that the wish is gone (AC-3.1)", :aggregate_failures do
      printing("47", "Psychic Frog")
      add("47", quantity: "2")
      undo(last_line)
      expect(response).to redirect_to(collection_number_entry_path(**page_params, to: "wishlist"))
      follow_redirect!
      expect(response.body).to include("Undid 2 × Psychic Frog from your wishlist.")
      expect(response.body).not_to include("You now want", "This list:")
      expect(account.wishes).to be_empty
    end

    it "undo answers with what is still wanted (AC-3.2)", :aggregate_failures do
      wish = wish_for(printing("47", "Psychic Frog"), quantity: 2, max_price_cents: 400, note: "for the binder")
      add("47")
      undo(last_line)
      expect(flash[:notice]).to eq("Undid 1 × Psychic Frog from your wishlist. You now want 2.")
      expect(wish.reload).to have_attributes(quantity: 2, max_price_cents: 400, note: "for the binder")
    end

    it "refuses to undo a line whose wish has changed (AC-3.4)", :aggregate_failures do
      printing("47")
      add("47", quantity: "2")
      line = last_line
      line.wish.update!(quantity: 1)
      undo(line)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("That wish has changed, so this can&#39;t be undone here.")
      expect(account.wishes.sole.quantity).to eq(1)
      expect(line.reload.undone_at).to be_nil
    end

    it "another account's wish line is 404 (AC-3.6)", :aggregate_failures do
      theirs = NumberEntry.add!(account: create(:user).account, entry: printing("47"), quantity: 2, finish: "nonfoil",
        line_key: "a" * 32, destination: "wishlist").line
      undo(theirs)
      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("That line is no longer in your list.")
      expect(theirs.wish.reload.quantity).to eq(2)
      expect(theirs.reload.undone_at).to be_nil
    end

    it "undoing a wish line keeps the bulk Undo (AC-3.10)", :aggregate_failures do
      printing("47")
      printing("12")
      add("47")
      add("12", to: nil)
      removal = BulkRemoval.create!(session: user.sessions.last, account:, copies: 1, lots_data: [])

      undo(account.number_entry.lines.find_by!(wish: account.wishes.sole)) # the line wants what the wish does, so the wish goes
      expect(account.wishes).to be_empty
      expect(removal.reload).to be_undoable

      undo(account.number_entry.lines.find_by!(lot: account.lots.sole), to: nil)
      expect(account.lots).to be_empty
      expect(removal.reload).not_to be_undoable
    end

    it "Done keeps the wishes (AC-3.8)", :aggregate_failures do
      printing("47")
      printing("12")
      add("47")
      add("12", to: nil)
      post collection_number_entry_ending_path
      expect(response).to redirect_to(collection_path)
      expect(account.reload.number_entry).to be_nil
      expect(account.wishes.sole.quantity).to eq(1)
      expect(account.lots.sole.quantity).to eq(1)
    end

    it "the collection destination touches no wish (AC-2.11)", :aggregate_failures do
      wish = wish_for(printing("47"), quantity: 2)
      before = wish.attributes
      add("47", to: nil)
      undo(last_line, to: nil)
      expect(response).to have_http_status(:see_other)
      expect(account.wishes.sole.attributes).to eq(before)
    end
  end
end

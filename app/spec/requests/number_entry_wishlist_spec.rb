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

  before { sign_in_as(user) }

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
      [ { number: "999" }, { number: "50", quantity: "0" }, { number: "50", finish: "foil" }, { number: "  " } ].each do |line|
        add(line.fetch(:number), **line.except(:number))
        expect(response).to have_http_status(:unprocessable_content), line.inspect
      end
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

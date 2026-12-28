require "rails_helper"

# Spec 174 decision 7: every add goes through `Lot.add!`, so a new caller of it is limited at once, and has to say the
# refusal where its own other refusals are said. Until it does, the application controller's fallback answers it.
RSpec.describe "Every way of adding answers the plan's refusal", :hosted, type: :request do
  let(:user) { create(:user) }
  let(:entry) { create(:mtg_printing).entry }

  # The files of `app/` with a line of code that calls `Lot.add!`.
  def callers
    Rails.root.glob("app/**/*.{rb,erb}").select do |path|
      path.each_line.any? { it.include?("Lot.add!(") && !it.lstrip.start_with?("#") }
    end.map { it.relative_path_from(Rails.root).to_s }
  end

  def refuse_wishes
    reached = Household::EntryLimit::Reached.new(count: 550, limits: Household::Plan.find("free").limits, plan_name: "Free")
    # A wish addition rescues no refusal of its own, so it stands for a way not written yet.
    allow(Wish).to receive(:add!).and_raise(reached)
  end

  def add_a_wish(referer:)
    post catalog_entry_wish_additions_path(entry), params: { wish: { printing: "any", finish: "", quantity: "1" } },
      headers: { "HTTP_REFERER" => referer }
  end

  def sentence
    "Nothing was added. You have 550 different printings, and the Free plan takes no new one past 550. Remove some, or ask " \
      "whoever runs this site for a larger plan."
  end

  it "knows every caller of Lot.add!" do
    expect(callers).to match_array(%w[
      app/controllers/catalog/quick_adds_controller.rb
      app/controllers/lots_controller.rb
      app/models/bulk_removal.rb
      app/models/deck/proxy/add_copy.rb
      app/models/number_entry.rb
      app/models/scanner/sitting.rb
      app/models/wish/got_it.rb
    ]), "A new caller of Lot.add!: say the plan's refusal where that action says its other refusals (spec 174 decision 7), " \
        "add its way to spec/requests/entry_limit_adds_spec.rb, then list it here."
  end

  it "answers a refusal no way handled with the page it came from", :aggregate_failures do
    sign_in_as(user)
    refuse_wishes

    add_a_wish(referer: "http://www.example.com/decks")

    expect(response).to have_http_status(:see_other).and redirect_to("/decks")
    expect(flash[:alert]).to eq(sentence)
  end

  it "goes to the collection when the page it came from is another site's", :aggregate_failures do
    sign_in_as(user)
    refuse_wishes

    add_a_wish(referer: "http://elsewhere.example/decks")

    expect(response).to have_http_status(:see_other).and redirect_to(collection_path)
    expect(flash[:alert]).to eq(sentence)
  end
end

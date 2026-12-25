require "rails_helper"

# Spec 122 decision 7: a removed member is told once, on the first page with a status line that they are shown.
RSpec.describe "The alert of a removed member", type: :request do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }
  let(:sentence) { "You're no longer in Ada's household." }

  before { join_household(sam, of: ada) }

  def html = Nokogiri::HTML5(response.body)
  def status = html.at("#status")
  def alert = status&.at("p.c-status__message.c-status__message--alert[data-turbo-temporary]")
  def status_messages = status.css(".c-status__message").map { it.text.squish }
  def prefetch_meta = html.at("meta[name='turbo-prefetch']")
  def owed = User.find(sam.id).removed_from_household
  def remove_sam = Household::Leaving.new(user: ada).remove!(sam.id)

  def statements(&)
    seen = []
    ActiveSupport::Notifications.subscribed(->(*, payload) { seen << payload[:sql] }, "sql.active_record", &)
    seen
  end

  # Spec 123 supersedes spec 122 AC-3.8 in part: a page asks whether households show, which names memberships. The alert
  # itself still reads no household table.
  def expect_no_household_table(seen)
    expect(seen.grep(/\b(households|household_invitations)\b/i)).to be_empty
  end

  it "says it on the next page only, naming no household table (AC-3.1, AC-3.8)", :aggregate_failures do
    sign_in_as(sam)
    remove_sam

    seen = statements { get collection_path }

    expect(alert&.text).to eq(sentence)
    # Nothing but the line: Turbo takes it out of the page it keeps, and whitespace left behind would draw an empty strip.
    expect(status.children.map(&:name)).to eq([ "p" ])
    expect(prefetch_meta).to be_nil
    expect(owed).to be_nil
    expect_no_household_table(seen)

    get collection_path

    expect(response).to have_http_status(:ok)
    expect(status.inner_html).to eq("")
  end

  it "says it after signing in, on the first page with a status line (AC-3.2)", :aggregate_failures do
    remove_sam
    get scanner_path
    expect(response).to redirect_to(new_session_path)

    sign_in_as(sam)
    expect(response).to redirect_to(scanner_path)
    follow_redirect!
    expect(response).to have_http_status(:ok)
    expect(html.text).not_to include("no longer in")
    expect(owed).to eq("Ada's household")

    get collection_path

    expect(alert&.text).to eq(sentence)
  end

  # Requests that don't show the person a page with a status line, each with the status it answers.
  def unshown_requests
    {
      "a HEAD" => [ -> { head collection_path }, 200 ],
      # turbo-rails draws a frame's answer in its own layout, with no status line, which is what keeps the alert here; the
      # concern's `turbo_frame_request?` guards a frame layout of the app's own.
      "a Turbo frame's request" => [ -> { get collection_path, headers: { "Turbo-Frame" => "results" } }, 200 ],
      "the scanner" => [ -> { get scanner_path }, 200 ],
      "a redirecting GET" => [ -> { get new_household_membership_removal_path }, 302 ],
      "a form's answer" => [ -> { post locations_path, params: { location: { name: "" } } }, 422 ]
    }
  end

  it "keeps the alert for a page the person is shown (AC-3.3)", :aggregate_failures do
    sign_in_as(sam)
    remove_sam

    unshown_requests.each do |name, (request, answer)|
      request.call
      expect(response).to have_http_status(answer), "#{name} answered #{response.status}"
      expect(response.body).not_to include("no longer in"), "#{name} says it"
      expect(owed).to eq("Ada's household"), "#{name} used it up"
    end

    get collection_path

    expect(alert&.text).to eq(sentence)
  end

  it "neither shows nor uses it on a prefetch, and turns prefetch off (AC-3.4)", :aggregate_failures do
    sign_in_as(sam)
    remove_sam

    get collection_path, headers: { "X-Sec-Purpose" => "prefetch" }

    expect(alert).to be_nil
    expect(prefetch_meta&.[]("content")).to eq("false")
    expect(html.at("head meta[name='turbo-prefetch']")).to be_present
    expect(owed).to eq("Ada's household")

    get collection_path

    expect(alert&.text).to eq(sentence)
    expect(prefetch_meta).to be_nil
  end

  it "leaves prefetch on for a person owed nothing", :aggregate_failures do
    sign_in_as(sam)

    get collection_path, headers: { "X-Sec-Purpose" => "prefetch" }

    expect(response).to have_http_status(:ok)
    expect(prefetch_meta).to be_nil
  end

  it "stands above the page's own result line and its Undo (AC-3.5)", :aggregate_failures do
    sign_in_as(sam)
    lot = owned_printing("Lightning Bolt", account: sam.account)
    remove_sam

    post collection_selection_path, params: { q: "" }
    patch collection_selection_path, params: { go: "remove", q: "", rendered_q: "", all_rendered: "0", shown_ids: [ lot.id ], ticked_ids: [ lot.id ] }
    post collection_bulk_removals_path
    follow_redirect!

    expect(status_messages).to eq([ sentence, "Removed 1 item from your collection. Undo" ])
    expect(status.children.first["class"]).to eq("c-status__message c-status__message--alert")

    undo = html.at("#status form.c-status__action")
    post undo["action"], params: { return_to: undo.at("input[name=return_to]")["value"] }

    expect(flash[:notice]).to eq("Restored 1 item to your collection.")
    expect(Lot.where(account: sam.account).sum(:quantity)).to eq(1)
  end

  it "says nothing to a leaver or anyone else, and costs a person owed nothing no query (AC-3.7, AC-3.8)", :aggregate_failures do
    sign_in_as(sam)
    delete household_membership_path
    follow_redirect!
    expect(status_messages).to eq([ "You left Ada's household." ])

    [ sam, ada ].each do |user|
      delete session_path # signing in while signed in only redirects
      sign_in_as(user)
      get collection_path # the first page after signing in, which may say so

      seen = statements { get collection_path }

      expect(status.inner_html).to eq("")
      expect(seen.grep(/UPDATE "users"/i)).to be_empty
      expect(seen.grep(/removed_from_household/i)).to be_empty
      expect_no_household_table(seen)
    end
  end
end

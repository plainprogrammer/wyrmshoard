require "rails_helper"

# Spec 127 FR-2, AC-4.1: the standing sweep of the household collection's pages. It opens every page of a collection over
# data of every kind, in the household collection, and fails on any sentence of the app's that says "you", "your",
# "yours" or "my" and isn't listed in `allowed_sentences`, so a new page or sentence that does fails here.
#
# Judged: the text of the body without scripts, styles and the switch (whose "My collection" is spec 113's), every
# `aria-label`, `placeholder`, `title` and `alt`, the label of every submit and button input, and `<title>`. The
# sentences the page's scripts write (the scanner's camera, session, capture and add lines, in
# `app/javascript/controllers/`, `card_reader_controller.js` above all) aren't reached; those that say "you" or "your"
# speak of the reader acting, or of their own browser, connection and session (spec 127 decision 4).
RSpec.describe "The words of the household collection's pages", type: :request do
  include CollectionPagesHelpers

  # The sentences that stay in the household collection, each with its reason; this list is their one home
  # (spec 127 decision 4).
  def allowed_sentences = [
    # The reader acting or choosing (decision 4): the price a member would pay for a wished card, on the wish's form.
    /\APrice you'd pay \([A-Z]{3}\)\z/,
    /\AThe most you would pay for one copy\.\z/,
    # The reader acting or choosing (decision 4): the same price on a wish's row, and the tag that judges a price by it.
    /\AYou'd pay .+\z/,
    /\AAt or under your price\z/,
    # The scanner's running line, which stays (decision 5): what cards get, on a sitting with nothing scanned yet.
    /\ACards you scan now: .+\.\z/,
    # The reader choosing (decision 4): the printing of a Got it.
    /\AWhich printing did you get\?\z/,
    # The reader choosing (decision 4): the currency.
    /\AThey keep their amounts and are shown in the currency you choose\.\z/,
    # The reader acting (decision 4).
    /\AYou can undo this right afterwards\.\z/,
    # The reader acting (decision 4): the sitting's end.
    /\AYou added \d+ cards? to the household collection in this sitting\.\z/,
    # The reader as a person, here their connection (decision 4): the scanner's notice that it couldn't load.
    /\ACheck your connection and load it again\.\z/,
    # The member's own collection, the destination, seen from the household's (spec 139).
    /\AMove copies of .+ to your collection\z/,
    # The member's own collection, the destination, seen from the household's (spec 139).
    /\APlace in your collection\z/,
    # The member's own collection, the destination, seen from the household's (spec 139).
    /\AOnly you can see them there\.\z/,
    # The member's own collection, the destination, seen from the household's (spec 139).
    /\AMove to my collection\z/,
    # The member's own collection, the destination, seen from the household's (spec 139): the card page's row menu item.
    /\AMove to my collection…\z/,
    # The member's own collection, the destination, seen from the household's (spec 140): a bulk move's heading.
    /\AMove [\d,]+ items? to your collection\z/,
    # The member's own collection, the destination, seen from the household's (spec 139).
    /\AMoved .+ to your collection.*\z/,
    # The member's own collection, the destination, seen from the household's (spec 141): a deck move's heading.
    /\AMove .+ to your collection\?\z/,
    # The member's own collection, the destination, seen from the household's (spec 141).
    /\AOnly you can see it there\.\z/,
    # The member's own collection, the destination that refused a deck, seen from the household's (spec 141).
    /\AYour collection already has (a place or a deck named “.+”|500 places and decks)\.\z/
  ]

  # Elements that carry on a sentence; any other one ends it, as does a link styled as a control of its own and each item
  # of a wish's prices, which are spans laid out apart with no full stop between them.
  def inline_elements = %w[a abbr b bdi code em i kbd mark q s small span strong sub sup time u wbr]

  def items_of_their_own = %w[c-wish__market c-wish__pay c-badge]

  def html = Nokogiri::HTML5(response.body)

  def runs_of_text(node, runs = [ +"" ])
    node.children.each do |child|
      next runs.last << child.text if child.text?
      next unless child.element?

      inline = inline_elements.include?(child.name) && !(child.name == "a" && child["class"]) &&
        !child["class"].to_s.split.intersect?(items_of_their_own)
      runs << +"" unless inline
      runs_of_text(child, runs)
      runs << +"" unless inline
    end
    runs
  end

  # Every sentence of the page that says one of the four words.
  def sentences_of_the_reader
    page = html
    page.css("script, style, .c-scope").each(&:remove)
    attributes = page.css("[aria-label], [placeholder], [title], [alt]").flat_map { |element| %w[aria-label placeholder title alt].map { element[it] } }
    inputs = page.css("input[type=submit], input[type=button]").map { it["value"] }
    texts = runs_of_text(page.at_css("body")) + attributes + inputs + [ page.at_css("title")&.text ]
    texts.compact.flat_map { it.squish.split(/(?<=[.?!])\s+/) }.grep(/\b(?:you|yours?|my)\b/i).uniq
  end

  def judge(name, found)
    expect([ 200, 409, 422 ]).to include(response.status), "#{name} answered #{response.status}"
    sentences_of_the_reader.each { found[it] ||= name }
  end

  # Judges the page, and makes sure it drew the state it was opened for: a state that stopped being drawn would be swept
  # no longer, and nothing else would say so.
  def judge_state(name, drawn, found)
    judge(name, found)
    expect(html.at_css("body").text.squish).to include(drawn), "#{name} didn't draw \"#{drawn}\""
  end

  # What {CollectionPagesHelpers#fill} leaves no room for, so it is asked before: the collection's empty states, and a
  # sitting with a condition set and nothing scanned.
  def sweep_the_empty_states(found)
    { collection_path => "No cards in the household collection yet.",
      wishes_path => "The household wishlist lists the cards the household wants.",
      decks_path => "No decks yet.",
      locations_path => "No locations yet." }.each do |path, drawn|
      get path
      judge_state(path, drawn, found)
    end
    patch scanner_sitting_path, params: { kind: "shared", sitting: { condition: "near_mint" } },
      headers: { "Accept" => "text/vnd.turbo-stream.html" }
    get scanner_path
    judge_state("an empty sitting with a condition set", "Cards you scan now: Near mint.", found)
  end

  # A number-entry line and a scanner entry whose copies have gone since they were added.
  def sweep_the_changed_lines(records, found)
    records[:account].lots.destroy_all
    { collection_number_entry_path(type: "mtg", set: records[:set].code, language: "en") => "main li .c-tag",
      scanner_path => "#scanner_sitting .c-tag" }.each do |path, tag|
      get path
      judge(path, found)
      expect(html.css(tag).map { it.text.squish }).to include("Changed in the household collection"), "#{path} drew no changed line"
    end
  end

  def expect_the_households_words(user)
    account = household_collection_of(user)
    use_household_collection(user)
    found = {}
    sweep_the_empty_states(found)
    records = fill(account)
    work_in(user, records)
    pages(records).each do |path|
      get path
      judge(path, found)
    end
    get wishes_path
    [ "You'd pay $3.00", "At or under your price" ].each { judge_state("a wish within its limit", it, found) }
    pages_after_a_write(user, records) { judge(it, found) }
    sweep_the_changed_lines(records, found)
    expect_only_listed(found)
  end

  def expect_only_listed(found)
    unlisted = found.reject { |sentence, _page| allowed_sentences.any? { it.match?(sentence) } }
    expect(unlisted).to be_empty, "these sentences speak to the reader of the household's cards:\n" +
      unlisted.map { |sentence, page| "  #{page}: #{sentence}" }.join("\n")
  end

  describe "says you or my nowhere in the household collection but in a listed sentence (AC-4.1)" do
    it "in a household of two", :aggregate_failures do
      _owner, member = household_of_two
      sign_in_as(member)

      expect_the_households_words(member)
    end

    it "in a household of one that has a household collection", :aggregate_failures do
      owner, member = household_of_two
      member.destroy!
      sign_in_as(owner)

      expect_the_households_words(owner)
    end
  end

  # Spec 174 decision 14: past its plan's limit a household has the banner on every page of a collection and a refused
  # add or import says why, none of them speaking of the reader.
  describe "says you or my nowhere past a plan's limit either (spec 174 AC-1.3)", :hosted do
    let(:member) { household_of_two.last }
    let(:account) { household_collection_of(member) }

    before do
      sign_in_as(member)
      use_household_collection(member)
    end

    # The pages with the household's data and 550 printings more, its stored count brought up to date.
    def over_the_limit
      records = fill(account)
      work_in(member, records)
      fill_printings(account, 550)
      Household::EntryCount.recount!(account.household_id)
      records
    end

    def judge_the_refusals(records, found)
      post catalog_entry_quick_add_path(printing("Unheld Card")), params: drawn_for_household
      judge_state("a refused add", "Nothing was added. The household has", found)
      remove_loans(records)
      file = import_upload_file(import_file(member, [ import_row(printing("Another Unheld Card")) ]))
      fill_printings(member.account, 600)
      post collection_import_preview_path, params: { export_file: file, **drawn_for_household }
      judge_state("a refused import", "This file can't be applied: the household would have", found)
    end

    it "with the banner and the refusals", :aggregate_failures do
      records = over_the_limit
      found = {}

      pages(records).each do |path|
        get path
        judge(path, found)
      end
      get collection_path
      judge_state("the banner", "so no new printing can be added", found)
      judge_the_refusals(records, found)

      expect_only_listed(found)
    end
  end

  # Only a controller of a collection words its lines by it (decision 7): the admin's say what they say in either.
  it "leaves the admin's lines as they are in a household collection session (AC-3.3)", :aggregate_failures do
    owner, _member = household_of_two
    admin = join_household(create(:admin), of: owner)
    sign_in_as(admin)
    use_household_collection(admin)

    post admin_users_path, params: { user: { name: "Ada", email_address: "ada@example.test", password: "correct horse battery" } }
    expect(flash[:notice]).to eq("Added Ada.")

    patch admin_user_path(User.find_by!(name: "Ada")), params: { user: { name: "Ada", email_address: "ada@example.test", password: "" } }
    expect(flash[:notice]).to eq("Saved.")
  end

  # A page the sweep doesn't open would say what it likes (AC-4.1's "a new page fails this").
  describe "every page of a collection" do
    # GET routes of a controller that acts on a collection that draw no page to judge, each with why.
    def unswept = {
      "collections#root" => "a redirect to the collection page",
      "collections/exports#show" => "the export file, not a page",
      "scanner/art_indexes#show" => "the art index, a binary file",
      "ocr_assets#show" => "the OCR engine's files",
      "scanner/measurements#show" => "the development-only measurement page, which acts on the own tools of the developer"
    }

    def read_routes
      Rails.application.routes.routes.select { it.verb == "GET" }.filter_map do |route|
        controller, action = route.defaults.values_at(:controller, :action)
        next if controller.nil? || controller.start_with?("active_storage/", "rails/", "turbo/", "action_mailbox/")

        "#{controller}##{action}" if "#{controller}_controller".camelize.constantize.try(:acts_on_collection?)
      end.uniq
    end

    it "sweeps every page of a collection", :aggregate_failures do
      records = fill(create(:user).account)
      every_page = pages(records) | crossing_pages(records) | loan_pages(records) # a person alone has none of these among their pages
      swept = every_page.map { Rails.application.routes.recognize_path(it, method: :get).values_at(:controller, :action).join("#") }

      expect(read_routes - swept - unswept.keys).to be_empty, "the sweep opens no page of #{(read_routes - swept - unswept.keys).join(", ")}"
      expect(unswept.keys - read_routes).to be_empty
    end
  end
end

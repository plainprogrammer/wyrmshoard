require "rails_helper"

# Spec 127 FR-2, AC-4.1: the standing sweep of the household collection's pages. It opens every page of a collection over
# data of every kind, in the household collection, and fails on any sentence of the app's that says "you", "your",
# "yours" or "my" and isn't listed in `allowed_sentences`, so a new page or sentence that does fails here.
#
# Judged: the text of the body without scripts, styles and the switch (whose "My collection" is spec 113's), every
# `aria-label`, `placeholder`, `title` and `alt`, the label of every submit and button input, and `<title>`. The
# sentences the page's scripts write (the scanner's camera and capture lines, `app/javascript/scanner/`) aren't reached;
# all of them speak of the reader acting or choosing (spec 127 decision 4).
RSpec.describe "The words of the household collection's pages", type: :request do
  include CollectionPagesHelpers

  # The sentences that stay in the household collection, each with its reason; this list is their one home
  # (spec 127 decision 4).
  def allowed_sentences = [
    # The reader acting or choosing (decision 4): the price a member would pay for a wished card, on the wish's form.
    /\APrice you'd pay \([A-Z]{3}\)\z/,
    /\AThe most you would pay for one copy\.\z/,
    # The reader choosing (decision 4): the printing of a Got it.
    /\AWhich printing did you get\?\z/,
    # The reader choosing (decision 4): the currency.
    /\AThey keep their amounts and are shown in the currency you choose\.\z/,
    # The reader acting (decision 4).
    /\AYou can undo this right afterwards\.\z/,
    # The reader as a person, here their connection (decision 4): the scanner's notice that it couldn't load.
    /\ACheck your connection and load it again\.\z/
  ]

  # Sentences a later task of the plan words, by that task; each goes as its task words it.
  def not_yet_sentences = {
    /\ASearch your collection\z/ => "T1",
    /\ANo cards in your collection yet\.\z/ => "T1",
    /\AYour copies\z/ => "T1",
    /\AOn your wishlist: want \d+\z/ => "T1",
    /You own \d+\z/ => "T1",
    /\AAdd .+ to your wishlist( · Household · Wyrm's Hoard)?\z/ => "T1",
    /\AEdit your wish for / => "T1",
    /\ARemove .+ from your wishlist\?\z/ => "T1",
    /\ARemove from your wishlist · / => "T1",
    /\AIt doesn't change your collection\.\z/ => "T1",
    /\AMy copies \(/ => "T2",
    /\AThis removes the whole lot from your collection\.\z/ => "T2",
    /\AThis removes [\d,]+ items? in [\d,]+ lots? from your collection\.\z/ => "T2",
    /\AThis removes the location from your list\.\z/ => "T2",
    /\ANo (lot or )?copy in your collection is removed or changed\.\z/ => "T2",
    /a proxy is a card the deck needs that you don't own\.\z/i => "T2",
    /\AUse my copy( of .+)?\z/ => "T2",
    /\AAdded \d+ × .+ to your collection\.\z/ => "T3",
    /\AYou added \d+ cards? in this sitting\.\z/ => "T3",
    /\AThey stay in your collection; / => "T3",
    /\APreviewing (shows what importing it would do and changes|changed) nothing in your collection\.\z/ => "T4",
    /\ADownload your current collection first\.\z/ => "T4",
    /\AThis file was written before .+, so your \w+ would stay/ => "T4",
    /\ABack to your collection\z/ => "T4",
    /\AChanging the currency doesn't convert the prices you've entered\.\z/ => "T4",
    /\ARemoved [\d,]+ items? from your collection\.\z/ => "T5",
    /\AAdded .+ to your collection, and you still want [\d,]+\.\z/ => "T5"
  }

  # Elements that carry on a sentence; any other one ends it, as does a link styled as a control of its own.
  def inline_elements = %w[a abbr b bdi code em i kbd mark q s small span strong sub sup time u wbr]

  def html = Nokogiri::HTML5(response.body)

  def runs_of_text(node, runs = [ +"" ])
    node.children.each do |child|
      next runs.last << child.text if child.text?
      next unless child.element?

      inline = inline_elements.include?(child.name) && !(child.name == "a" && child["class"])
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

  def expect_the_households_words(user)
    records = fill(household_collection_of(user))
    use_household_collection(user)
    work_in(user, records)
    found = {}
    pages(records).each do |path|
      get path
      judge(path, found)
    end
    pages_after_a_write(user, records) { judge(it, found) }
    expect_only_listed(found)
  end

  def expect_only_listed(found)
    patterns = allowed_sentences + not_yet_sentences.keys
    unlisted = found.reject { |sentence, _page| patterns.any? { it.match?(sentence) } }
    expect(unlisted).to be_empty, "these sentences speak to the reader of the household's cards:\n" +
      unlisted.map { |sentence, page| "  #{page}: #{sentence}" }.join("\n")

    stale = not_yet_sentences.keys.reject { |pattern| found.keys.any? { pattern.match?(it) } }
    expect(stale).to be_empty, "take these out of not_yet_sentences, no page says them: #{stale.map(&:source).join(", ")}"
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
      swept = pages(records).map { Rails.application.routes.recognize_path(it, method: :get).values_at(:controller, :action).join("#") }

      expect(read_routes - swept - unswept.keys).to be_empty, "the sweep opens no page of #{(read_routes - swept - unswept.keys).join(", ")}"
      expect(unswept.keys - read_routes).to be_empty
    end
  end
end

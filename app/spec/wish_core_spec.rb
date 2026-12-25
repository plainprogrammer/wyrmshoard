require "rails_helper"
require "tempfile"

# Spec 110 AC-1.5 (FR-4): the wish list is core code. Its model, controllers, views, helper, the card page's menu item and line
# and the printings page's menu never name a collectible, a source, a deck format or a zone: the finishes and their words come from a collectible's
# vocabulary, and a card page's own view can't be listed, since its source link names the source. A name is matched anywhere in
# a word, comments included (issue #209), and the format and zone keys as words of their own, as `spec/deck_core_spec.rb`
# matches them; no wish file has a use for a zone, so `considering` is among them. `main` is a common word in views and is
# reviewed by eye. Known limit: a CamelCase compound (`ModernDeck`) passes.
RSpec.describe "The wish list code", type: :config do
  let(:game_names) { /mtg|scryfall|magic/i }
  let(:format_and_zone_keys) { /(?<![a-z])(casual|standard|pioneer|modern|legacy|vintage|pauper|commander|sideboard|considering)(?![a-z])/i }

  # The wish files the guard covers, by glob.
  let(:patterns) do
    %w[
      app/models/wish.rb app/models/wish/**/*.rb app/helpers/wishes_helper.rb
      app/controllers/wishes_controller.rb app/controllers/wishes/**/*.rb app/controllers/wish_additions_controller.rb
      app/views/wishes/**/*.erb app/views/wish_additions/*.erb
      app/views/catalog/entries/_wish_menu_item.html.erb app/views/catalog/entries/_wish_line.html.erb
      app/views/catalog/identities/_wish_menu.html.erb
    ]
  end

  let(:files) { patterns.flat_map { |pattern| Rails.root.glob(pattern) }.uniq }

  def naming?(text) = text.match?(game_names) || text.match?(format_and_zone_keys)

  def relative(files) = files.map { |file| file.relative_path_from(Rails.root).to_s }

  # The model and its nine classes, the helper, five controllers, the seven wish views, the add form and the three partials.
  it "covers every file of the feature" do
    expect(files.size).to eq(9 + 1 + 1 + 5 + 7 + 1 + 3)
  end

  it "names every file it lists, each of which exists" do
    expect(patterns.reject { |pattern| Rails.root.glob(pattern).any? }).to be_empty
  end

  it "names no collectible, source, format or zone key (comments included)" do
    expect(relative(files.select { |file| naming?(file.read) })).to be_empty
  end

  describe "the matcher" do
    def named_in(text)
      Tempfile.create([ "wish_core_guard", ".rb" ]) do |file|
        file.write(text)
        file.flush
        naming?(File.read(file.path))
      end
    end

    it "fails on a name of a game, a source, a format or a zone, in code or a comment", :aggregate_failures do
      [ "scryfall_id", "MTGPrinting", "# a Magic card", "format = 'modern'", "zones: %w[main sideboard]", "zone.key == 'considering'",
        "# the Standard format" ].each do |text|
        expect(named_in(text)).to be(true), "#{text.inspect} passed the guard"
      end
    end

    it "passes the core's own words", :aggregate_failures do
      [ "# the main card", "<main class=\"c-main\">", "vocabulary.finish_label(finish)", "Catalog.collecting_for(type)", "formatter" ].each do |text|
        expect(named_in(text)).to be(false), "#{text.inspect} failed the guard"
      end
    end
  end
end

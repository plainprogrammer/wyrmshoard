require "rails_helper"

RSpec.describe "Design system files" do
  let(:root) { Rails.root }

  it "installs the export's stylesheets, fonts and logos", :aggregate_failures do
    %w[tokens components additions].each { |name| expect(root.join("app/assets/stylesheets/wyrms_hoard/#{name}.css")).to exist }
    expect(root.glob("app/assets/fonts/wyrms_hoard/*.woff2").size).to eq(4)
    expect(root.glob("app/assets/images/wyrms_hoard/*.svg").size).to eq(2)
    expect(root.glob("app/assets/images/wyrms_hoard/*.svg").map { it.basename.to_s }).to contain_exactly("wyrms-hoard-mark.svg", "wyrms-hoard-mark-reversed.svg")
  end

  it "names the application in the web app manifest (spec 092 AC-6.7)", :aggregate_failures, type: :config do
    manifest = JSON.parse(ERB.new(Rails.root.join("app/views/pwa/manifest.json.erb").read).result)
    expect(manifest["name"]).to eq("Wyrm's Hoard")
    expect(manifest["description"]).to include("Wyrm's Hoard")
  end

  it "keeps colour literals and font families inside the design system directory" do
    offenders = root.glob("app/assets/stylesheets/**/*.css").reject { |path| path.to_s.include?("/wyrms_hoard/") }
      .select { |path| path.read.match?(/#\h{3,8}\b|rgba?\(|hsla?\(|font-family/i) }
    expect(offenders).to be_empty
  end

  it "removes feature 002's ad-hoc catalog styles" do
    expect(root.join("app/assets/stylesheets/application.css").read).not_to include(".catalog")
  end

  describe "the image fit override (spec 019)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }
    let(:block) { additions[%r{/\* -+ Image fit \(spec 019\).*?(?=\n\n/\* -|\z)}m] }

    it "keeps the rules in one block of their own, with no colour literal or font (AC-4.3)", :aggregate_failures do
      expect(additions.scan("spec 019").size).to eq(1)
      expect(block).to include(".c-tile__media img, .c-item__image img { object-fit:contain; }",
        "img.c-table__thumb { height:auto; object-fit:contain; }", ".c-item__image { position:relative; }")
      expect(block.scan(/^[^\s\/].*\{/).size).to eq(3)
      expect(block).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|font/i)
    end
  end

  describe "the unowned tile override (spec 021)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }
    let(:block) { additions[%r{/\* -+ Unowned tile \(spec 021\).*?(?=\n\n/\* -|\z)}m] }

    it "keeps the rules in one block of their own, with no colour literal or font (AC-3.2)", :aggregate_failures do
      expect(additions.scan("spec 021").size).to eq(1)
      expect(block).to include(".c-tile--owned-none .c-tile__media > img, .c-tile--owned-none .c-tile__missing { opacity:1; }",
        ".c-tilecell > .c-tile__add { margin-top:auto; }")
      expect(block.scan(/^[^\s\/].*\{/).size).to eq(2)
      expect(block).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|font/i)
    end

    it "leaves the export's fade and its override as the only rules that fade, filter or blend anything on a tile (FR-3)" do
      # Comments are dropped first, so only a rule's own declarations are read. The first of the two is the export's
      # (components.css), which still carries the fade; the second is the override that applies (spec 057 decision 12).
      rules = root.glob("app/assets/stylesheets/**/*.css")
        .flat_map { |path| path.read.gsub(%r{/\*.*?\*/}m, "").scan(/([^{}]*c-tile[^{}]*)(\{[^}]*\})/) }
      treating = rules.map(&:last).grep(/opacity|filter|mix-blend-mode/)
      expect(treating.map { |declarations| declarations.delete(" ") }.sort).to eq([ "{opacity:.45;}", "{opacity:1;}" ])
    end
  end

  describe "the market price block (spec 101)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }
    let(:block) { additions[%r{/\* -+ Market price \(spec 101\).*?(?=\n\n/\* -|\z)}m] }

    it "keeps the rules in one block of their own, above the reduced-motion block, with tokens only (AC-7.2)", :aggregate_failures do
      expect(additions.scan("spec 101").size).to eq(1)
      expect(additions.index("Market price (spec 101)")).to be < additions.index("Reduced motion, app-wide (spec 080")
      expect(block).to include(".c-price {", ".c-price__row {", ".c-price__finish {", ".c-price__amount {", ".c-price__source {", ".c-price__tag {", ".c-price__note {")
      expect(block).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|font-family|!important/i)
      expect(block.gsub(%r{/\*.*?\*/}m, "").scan(/font:[^;}]*/).reject { it.include?("var(--font-") }).to be_empty
    end

    it "has a document and a preview (AC-7.2)", :aggregate_failures do
      expect(root.join("docs/design-system/components/MarketPrice.md")).to exist
      expect(root.join("docs/design-system/previews/MarketPrice.html")).to exist
    end
  end

  describe "the household departures block (spec 122)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }
    let(:block) { additions[%r{/\* -+ Household departures \(spec 122\).*?(?=\n\n/\* -|\z)}m] }

    it "keeps the spacing rule in a block of its own, above the reduced-motion block", :aggregate_failures do
      expect(additions.scan("/* ---------- Household departures (spec 122)").size).to eq(1)
      expect(block.to_s.gsub(%r{/\*.*?\*/}m, "").strip).to eq(".c-status__message + .c-status__message { margin-top:var(--space-2); }")
      expect(block.to_s.scan(/spec \d+/).uniq).to eq([ "spec 122" ])
      expect(additions.index("Household departures (spec 122)").to_i).to be > additions.index("Households (spec 113)")
      expect(additions.index("Household departures (spec 122)").to_i).to be < additions.index("Reduced motion, app-wide (spec 080")
    end
  end

  describe "the licences page's block (spec 087)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }
    let(:block) { additions[%r{/\* -+ Licences \(spec 087\).*?(?=\n\n/\* -|\z)}m] }

    it "keeps the rules in one block of their own, with tokens only and a document (AC-1.10)", :aggregate_failures do
      expect(additions.scan("spec 087").size).to eq(1)
      expect(additions.index("Licences (spec 087)")).to be > additions.index("Footer (spec 018)")
      expect(additions.index("Licences (spec 087)")).to be < additions.index("Untabbed shell (spec 023)")
      expect(block).to include(".c-licences__text {", "var(--font-mono)", "max-height:24rem")
      expect(block).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|font-family|["']/i)
      expect(root.join("docs/design-system/components/Licences.md")).to exist
    end
  end

  describe "the untabbed shell (spec 023, spec 084 decision 11)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }
    let(:block) { additions[%r{/\* -+ Untabbed shell \(spec 023\).*?(?=\n\n/\* -|\z)}m] }

    it "keeps the rules in one block of their own, after the footer's, with no colour literal or font (AC-5.7)",
      :aggregate_failures do
      expect(additions.scan("spec 023").size).to eq(1)
      expect(additions.index("Untabbed shell (spec 023)")).to be > additions.index("Footer (spec 018)")
      expect(block).to include(".c-shell--untabbed > .c-footer { padding-bottom:calc(var(--space-4) + env(safe-area-inset-bottom)); }")
      expect(block).not_to include(".c-shell--untabbed > .c-main")
      expect(block.scan(/^\s*[^\s\/@].*\{/).size).to eq(1)
      expect(block).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|font/i)
    end
  end

  describe "the phone-first scanner's blocks (spec 080)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }
    let(:blocks) { additions.scan(%r{/\* -+ [^\n]*\(spec 080[^\n]*\n.*?(?=\n\n/\* -|\z)}m) }

    it "uses !important only in the reduced-motion block, which is the last block (FR-7)", :aggregate_failures do
      rules = root.glob("app/assets/stylesheets/**/*.css").map { |path| path.read.gsub(%r{/\*.*?\*/}m, "") }.join
      expect(rules.scan("!important").size).to eq(2)
      expect(blocks.last).to include("transition:none !important; animation:none !important;")
      expect(additions.rstrip).to end_with(blocks.last.rstrip)
    end

    it "keeps each part in a block of its own, with no colour literal and no font but the tokens' (AC-6.2)", :aggregate_failures do
      expect(blocks.map { it[%r{/\* -+ (.+?) \(spec 080}, 1] }).to eq([ "StatusBand", "Focused shell", "Sheet", "Scan shell", "Scan pane", "Reduced motion, app-wide" ])
      rules = blocks.map { it.gsub(%r{/\*.*?\*/}m, "") }
      expect(rules.grep(/#\h{3,8}\b|rgba?\(|hsla?\(/i)).to be_empty
      expect(rules.join.scan(/font(?:-family)?:[^;}]*/).reject { it.include?("var(--font-") || it == "font:inherit" }).to be_empty
    end

    it "sets box-sizing:border-box on each rule that sets a size (decision 15)" do
      # A rule sets a size when it gives width, height or a min- or max- of either a value with a digit in it other than a
      # bare 0 (so 100% and calc() count; none, auto and max-content don't). The test reads each rule on its own: a rule
      # that gets border-box from another rule on the same element still fails, so the decision holds literally. It reads
      # the innermost braces, so a rule inside @container or @media is read as a rule; it doesn't resolve var() or know
      # which elements a selector matches.
      rules = blocks.join.gsub(%r{/\*.*?\*/}m, "").scan(/([^{}]+)\{([^{}]*)\}/)
      sizing = rules.select { |_, body| body.match?(/(?<![\w-])(?:(?:min|max)-)?(?:width|height)\s*:\s*(?!0\s*(?:;|\z))[^;]*\d/) }
      offenders = sizing.reject { |_, body| body.match?(/box-sizing\s*:\s*border-box/) }.map { it.first.strip }
      expect(offenders).to be_empty, "Sized with no box-sizing:border-box: #{offenders.join(' | ')}"
    end
  end

  # Spec 105 (the wish list's design): two blocks of additions.css, each under a heading of its own. The header block holds
  # the rule that makes six links fit; the wish block holds the wish row, the card page's line and the wish pages' class.
  describe "the wish list's blocks (spec 105)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }
    let(:uncommented) { ->(text) { text.gsub(%r{/\*.*?\*/}m, "") } }

    # The block under `name`'s heading, to the next heading. A missing or repeated heading fails here, so a check of
    # what a block must not hold can't pass on a block that isn't there.
    def block(name)
      expect(additions.scan("/* ---------- #{name} (spec 105)").size).to eq(1)
      additions[%r{/\* -+ #{Regexp.escape(name)} \(spec 105\).*?(?=\n\n/\* -|\z)}m]
    end

    [ "Wish row", "Header room for six links" ].each do |name|
      describe name do
        it "is found once under its heading" do
          expect(block(name)).to be_present
        end

        it "keeps tokens only, with no colour literal, quote or !important", :aggregate_failures do
          rules = uncommented.call(block(name))
          expect(rules).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|["']|!important/i)
          expect(rules.scan(/font(?:-family)?:[^;}]*/).reject { it.include?("var(--font-") || it == "font:inherit" }).to be_empty
        end

        it "sets box-sizing:border-box on each rule that sets a size" do
          rules = uncommented.call(block(name)).scan(/([^{}]+)\{([^{}]*)\}/)
          sizing = rules.select { |_, body| body.match?(/(?<![\w-])(?:(?:min|max)-)?(?:width|height)\s*:\s*(?!0\s*(?:;|\z))[^;]*\d/) }
          offenders = sizing.reject { |_, body| body.match?(/box-sizing\s*:\s*border-box/) }.map { it.first.strip }
          expect(offenders).to be_empty, "Sized with no box-sizing:border-box: #{offenders.join(' | ')}"
        end

        it "cites none of the specs whose guards count their number in the file" do
          expect(block(name)).not_to match(/spec 0(?:19|21|23|87)/)
        end
      end
    end

    it "puts the header block directly after the five-link block, and both blocks before the reduced-motion block", :aggregate_failures do
      five = additions[%r{/\* -+ Header room for five links.*?(?=\n\n/\* -|\z)}m]
      expect(additions[(additions.index(five) + five.length)..]).to start_with("\n\n/* ---------- Header room for six links (spec 105")
      expect(additions.index("Wish row (spec 105)")).to be > additions.index("Untabbed shell (spec 023)")
      expect(additions.index("Wish row (spec 105)")).to be > additions.index("Licences (spec 087)")
      expect(additions.index("Wish row (spec 105)")).to be < additions.index("Reduced motion, app-wide (spec 080")
      expect(additions.index("Header room for six links (spec 105)")).to be < additions.index("Reduced motion, app-wide (spec 080")
    end

    it "gives the wish block no rule that fades, filters or blends anything (AC-2.4)" do
      expect(uncommented.call(block("Wish row"))).not_to match(/opacity|filter|mix-blend-mode/)
    end

    # Spec 110 FR-4: below 640px the export hides a page head's actions, and the printings page's head holds "Add to wishlist".
    it "keeps the printings page head actions on a phone", :aggregate_failures do
      expect(uncommented.call(block("Wish row"))).to include("@media (max-width: 639px) { .c-wishes .c-pagehead__actions { display:flex; } }")
      expect(root.join("app/views/catalog/identities/show.html.erb").read).to include(%(<main class="c-main c-wishes">))
    end
  end

  # Spec 113 (the households design): one block of additions.css under a heading of its own, before the reduced-motion block.
  describe "the households block (spec 113)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }

    def households_block
      expect(additions.scan("/* ---------- Households (spec 113)").size).to eq(1)
      additions[%r{/\* -+ Households \(spec 113\).*?(?=\n\n/\* -|\z)}m]
    end

    def rules = households_block.gsub(%r{/\*.*?\*/}m, "")

    it "keeps tokens only, with no colour literal, quote or !important (AC-5.2)", :aggregate_failures do
      expect(rules).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|["']|!important/i)
      expect(rules.scan(/font(?:-family)?:[^;}]*/).reject { it.include?("var(--font-") || it == "font:inherit" }).to be_empty
    end

    it "sets box-sizing:border-box on each rule that sets a size" do
      sizing = rules.scan(/([^{}]+)\{([^{}]*)\}/).select { |_, body| body.match?(/(?<![\w-])(?:(?:min|max)-)?(?:width|height)\s*:\s*(?!0\s*(?:;|\z))[^;]*\d/) }
      offenders = sizing.reject { |_, body| body.match?(/box-sizing\s*:\s*border-box/) }.map { it.first.strip }
      expect(offenders).to be_empty, "Sized with no box-sizing:border-box: #{offenders.join(' | ')}"
    end

    it "cites none of the specs whose guards count their number in the file, and comes before the reduced-motion block", :aggregate_failures do
      expect(households_block).not_to match(/spec (?:019|021|023|087|101)\b/)
      expect(additions.index("Households (spec 113)")).to be < additions.index("Reduced motion, app-wide (spec 080")
    end
  end

  # Spec 164 (the deck builder): its blocks of additions.css, each under a heading of its own, before the reduced-motion block.
  describe "the deck builder blocks (spec 164)" do
    let(:additions) { root.join("app/assets/stylesheets/wyrms_hoard/additions.css").read }

    def blocks = additions.scan(%r{/\* -+ [^\n]*\(spec 164[^\n]*.*?(?=\n\n/\* -|\z)}m)

    def rules = blocks.join("\n").gsub(%r{/\*.*?\*/}m, "")

    # Every style rule's selector list and body; at-rule preludes are not selectors.
    def style_rules = rules.scan(/([^{}]+)\{([^{}]*)\}/).map { |selector, body| [ selector.strip, body ] }

    def selectors = style_rules.flat_map { |selector, _| selector.split(/,(?![^()]*\))/) }.map(&:strip)

    it "has its blocks before the reduced-motion block", :aggregate_failures do
      expect(blocks).not_to be_empty
      expect(additions.rindex("(spec 164")).to be < additions.index("Reduced motion, app-wide (spec 080")
      expect(blocks.join).not_to match(/spec (?:019|021|023|087|101)\b/)
    end

    it "every selector names a deck builder class" do
      named = DeckBuilderMarkup::CLASSES.map { /\.#{it}(?![\w-])/ }
      expect(selectors.reject { |selector| named.any? { selector.match?(it) } }).to eq([])
    end

    # The phone's bar stands above the tab bar, which grows by the safe area; a browser with no inset can't show it.
    it "adds the safe area to every length that clears the tab bar on a phone", :aggregate_failures do
      clearances = rules.scan(/[\w-]+\s*:[^;{}]*\b(?:67|217|234|236|278|568)px[^;{}]*/)
      expect(clearances.size).to eq(6)
      expect(clearances.reject { it.include?("env(safe-area-inset-bottom)") }).to eq([])
    end

    it "keeps tokens only and sizes in border-box", :aggregate_failures do
      expect(rules).not_to match(/#\h{3,8}\b|rgba?\(|hsla?\(|["']|!important/i)
      expect(rules.scan(/font(?:-family)?:[^;}]*/).reject { it.include?("var(--font-") || it == "font:inherit" }).to be_empty
      sized = style_rules.select { |_, body| body.match?(/(?<![\w-])(?:(?:min|max)-)?(?:width|height)\s*:\s*(?!0\s*(?:;|\z))[^;]*\d/) }
      expect(sized.reject { |_, body| body.match?(/box-sizing\s*:\s*border-box/) }.map(&:first)).to eq([])
    end
  end
end

require "rails_helper"

# Spec 164: the deck builder's CSS, proved in headless Firefox before any view exists (#348 and #260 onward build the views).
RSpec.describe "Design system: the deck builder", type: :system do
  include DesignSystemProbe
  include DeckBuilderMarkup

  let(:user) { create(:user) }

  before do
    system_sign_in_as(user)
    visit locations_path
  end

  describe "the plan tags" do
    before { add_to_main(plan_tags) }

    # The first of each tag, in the order Proxy, To pull, To get.
    def tag_selectors = %w[c-proxy c-topull c-toget].map { ".plan-tags .#{it}" }

    # One computed property of the three tags, in that order.
    def of_tags(property) = tag_selectors.map { computed(it, property).first }

    # The border colour of every drawn tag, on every surface.
    def tag_borders = evaluate("return [...document.querySelectorAll('.plan-tags > span')].map((tag) => getComputedStyle(tag).borderTopColor)")

    %w[light dark].each do |name|
      it "tells the three tags apart by their outline, in the #{name} theme", :aggregate_failures do
        theme(name)
        expect(of_tags("border-top-style")).to eq(%w[dashed solid dotted])
        expect(of_tags("border-top-width")).to eq(%w[1px 1px 2px])
        expect(tag_selectors.map { box(it)["height"] }).to eq([ 22, 22, 22 ])
        expect(of_tags("background-color")).to eq([ "rgba(0, 0, 0, 0)" ] * 3)
      end

      it "keeps each outline at 3:1 and each word at 4.5:1 on every surface, in the #{name} theme", :aggregate_failures do
        theme(name)
        %w[--surface --surface-raised --surface-sunken].each do |surface|
          expect(contrast(token("--ink-muted"), token(surface))).to be >= 3
          expect(contrast(token("--ink"), token(surface))).to be >= 4.5
        end
        expect(tag_borders).to eq([ token("--ink-muted") ] * 9)
      end
    end

    it "can fail the contrast measure" do
      expect(contrast(token("--line"), token("--surface"))).to be < 3
    end

    # An element's text content, which is what assistive technology reads: the gap between the word and the count is layout.
    def content_of(selector) = evaluate("return document.querySelector(#{selector.to_json}).textContent")

    it "carries its word and its count" do
      expect(%w[c-topull c-toget].map { content_of(".plan-tags .#{it}") }).to eq([ "To pull 1", "To get 2" ])
    end
  end

  describe "the host" do
    it "puts a build screen into the page at exactly the viewport asked", :aggregate_failures do
      in_build(639, 360, main: "<p>zones</p>", bar: %(<div class="c-buildbar">bar</div>)) do
        expect(evaluate("return document.querySelector('main').nextElementSibling.className")).to eq("c-buildbar")
        expect(evaluate("return document.body.classList.contains('c-shell--build')")).to be(true)
      end
    end
  end
end

require "rails_helper"

# Spec 105: the wish list's design, proved in headless Firefox on the app's own pages. The six-link header is the live
# header with a sixth link cloned in (the app has five until the wish list's navigation is built, #489), measured in a
# narrow frame at the widths of AC-4.2.
RSpec.describe "Design system: the wish list", type: :system do
  include DesignSystemProbe

  let(:user) { create(:user) }

  before { system_sign_in_as(user) }

  # Spec 105 decision 10: six links first fit beside the text wordmark at F = 770px (the frame's width, scrollbar included,
  # which is what the header's media queries answer); the text returns from W = F + 25px.
  describe "a header with six links (AC-4.2, AC-4.3)" do
    # Opens the live header in a frame `width` px wide with the extra links cloned in, and yields its fit and its logo.
    def six_link_header(width, extra: [ "Wishlist" ])
      open_in_narrow_frame(collection_path, width:, ready: ".c-appbar__nav", height: 1200)
      within_narrow_frame do
        add_nav_links(*extra)
        found = header_fit
        yield found, logo
      end
    end

    [ 640, 700, 794, 795, 796, 1280 ].each do |width|
      it "six links fit at #{width}px, with the #{width < 795 ? 'mark' : 'text wordmark'}", :aggregate_failures do
        six_link_header(width) do |found, shown|
          expect(found["links"]).to eq(6)
          expect(found["lines"]).to eq(1)
          expect(header_fits?(found)).to be(true)
          expect(shown).to eq(width < 795 ? { "wordmark" => false, "mark" => true } : { "wordmark" => true, "mark" => false })
        end
      end
    end

    [ 640, 1280 ].each do |width|
      it "five links keep their padding and fit as before at #{width}px", :aggregate_failures do
        open_in_narrow_frame(collection_path, width:, ready: ".c-appbar__nav", height: 1200)
        within_narrow_frame do
          expect(header_fit["links"]).to eq(5)
          expect(header_fits?(header_fit)).to be(true)
          expect(computed(".c-appbar__nav a", "padding-left", "padding-right")).to eq(%w[12px 12px])
        end
      end
    end

    it "six links take the tighter padding", :aggregate_failures do
      six_link_header(1280) do |found, _shown|
        expect(found["links"]).to eq(6)
        expect(computed(".c-appbar__nav a", "padding-left", "padding-right")).to eq(%w[8px 8px])
      end
    end

    it "a seventh link does not fit at 640px (the measure can fail)", :aggregate_failures do
      six_link_header(640, extra: [ "Wishlist", "Trade binder" ]) do |found, _shown|
        expect(found["links"]).to eq(7)
        expect(header_fits?(found)).to be(false)
      end
    end
  end
end

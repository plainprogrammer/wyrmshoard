require "rails_helper"

# Pages of their own, served on a port of their own, with a stylesheet or a font that is still on its way once their content
# has been parsed: the app serves neither late, so the helper's wait (#544) can't be tried on the app's pages.
class LateAssetSite
  # The stylesheet comes this late, long after the frame's content is there to be found and short enough for one example.
  STYLESHEET_DELAY = 1 # seconds
  PAGES = {
    "/" => "<main>Top page</main>",
    # 2000px wide until the late sheet, so measured too early it scrolls sideways.
    "/late-stylesheet" => <<~HTML,
      <style>.wide { width: 2000px; height: 1px }</style><link rel="stylesheet" href="/late.css"><main><div class="wide"></div></main>
    HTML
    # The font is asked for only once the page has loaded: one asked for earlier holds the load event back in Firefox, and the
    # readyState half of the wait would then cover for the fonts half.
    "/late-font" => <<~HTML
      <style>@font-face { font-family: Late; src: url("/late.woff2"); font-display: swap } .late { font-family: Late, serif }</style>
      <body onload="document.querySelector('main').className = 'late'"><main>Late</main></body>
    HTML
  }.freeze

  def initialize
    @font = Thread::Queue.new
  end

  def call(env)
    case env["PATH_INFO"]
    when "/late.css"
      sleep STYLESHEET_DELAY
      [ 200, { "content-type" => "text/css" }, [ ".wide { width: auto }" ] ]
    when "/late.woff2"
      @font.pop(timeout: 30) # held until the example releases it, so it is still loading whenever the helper looks
      [ 404, {}, [] ]
    else
      [ 200, { "content-type" => "text/html" }, [ %(<!DOCTYPE html><link rel="icon" href="data:,">#{PAGES.fetch(env["PATH_INFO"])}) ] ]
    end
  end

  def release_font = @font.close
end

# The narrow-frame helper (spec/support/narrow_frame.rb) is what every phone-width example trusts to say a page doesn't
# scroll sideways (#318), so it is checked against a page it can make overflow.
RSpec.describe "The narrow-frame helper", type: :system do
  # A short frame, so the sign-up page (the first-run page, with no account yet) is taller than it and the frame draws its
  # vertical scrollbar (classic in system specs, about 12 to 15px by platform).
  def open_sign_up_frame
    visit new_registration_path
    open_in_narrow_frame(new_registration_path, width: 360, height: 320, ready: "main")
  end

  # Makes the frame's page scroll sideways by overflow px (a one-pixel-high box at the left edge, wider than the viewport) and
  # returns what the frame measured, so an example can't pass while its overflow or its scrollbar is not really there.
  def overflow_frame_page(overflow)
    within_narrow_frame do
      page.evaluate_script(<<~JS, overflow)
        (() => { const doc = document.documentElement
          const box = document.createElement("div")
          box.style.cssText = `position:absolute;left:0;top:0;height:1px;width:${doc.clientWidth + arguments[0]}px`
          document.body.append(box)
          return { scrollbar: window.innerWidth - doc.clientWidth, overflow: doc.scrollWidth - doc.clientWidth } })()
      JS
    end
  end

  it "reports a page that fits as fitting", :aggregate_failures do
    expect(open_sign_up_frame).to eq([ 360, true ])
    expect(narrow_frame_fits?).to be(true)
  end

  # The trap of #318: the old comparison was against innerWidth, which includes the scrollbar, so a page scrolling sideways
  # by less than the scrollbar's width passed whenever the frame scrolled vertically.
  it "reports a page that scrolls sideways by less than a scrollbar's width", :aggregate_failures do
    open_sign_up_frame
    measured = overflow_frame_page(5)
    expect(measured["scrollbar"]).to be > 5
    expect(measured["overflow"]).to eq(5)
    expect(narrow_frame_fits?).to be(false)
  end

  # A phone's viewport is its width, with no scrollbar taken from it; the frame's classic scrollbar is (about 12 to 15px by platform).
  it "opens a frame whose viewport is the width asked for, whatever the scrollbar", :aggregate_failures do
    visit new_registration_path
    expect(open_in_viewport_frame(new_registration_path, viewport: 360, height: 320, ready: "main")).to eq(360)
    within_narrow_frame do
      expect(page.evaluate_script("document.documentElement.clientWidth")).to eq(360)
      expect(page.evaluate_script("window.innerWidth")).to be > 360 # the scrollbar is drawn, and sits outside the viewport asked for
    end
    expect(narrow_frame_fits?).to be(true)
  end

  describe "a frame that has not settled" do # #544
    let(:site) { LateAssetSite.new }

    before { visit "#{Capybara::Server.new(site).boot.base_url}/" }

    after { site.release_font }

    it "is measured only once a late stylesheet applies" do
      expect(open_in_narrow_frame("/late-stylesheet", width: 360, ready: "main")).to eq([ 360, true ])
    end

    it "is not measured while a font is loading: the helper raises when its wait runs out" do
      expect { open_in_narrow_frame("/late-font", width: 360, ready: "main", wait: 1) }
        .to raise_error(Capybara::ExpectationNotMet, "/late-font had not settled after 1 s: readyState complete, fonts loading")
    end
  end

  # The same trap for the checks that run inside within_narrow_frame, or on the top page, and measure the page they are in.
  it "reports the same overflow for the page the driver is in", :aggregate_failures do
    open_sign_up_frame
    within_narrow_frame { expect(page_fits_sideways?).to be(true) }
    expect(overflow_frame_page(5)["scrollbar"]).to be > 5 # under a scrollbar wider than the overflow, the case the old measure missed
    within_narrow_frame { expect(page_fits_sideways?).to be(false) }
  end
end

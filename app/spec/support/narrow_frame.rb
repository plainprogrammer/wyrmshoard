# Headless Firefox won't open a window narrower than 500px, so phone widths are tested by loading
# the page in a fixed-width same-origin iframe (id "narrow") on top of the current page.
module NarrowFrame
  # arguments: none. Lays the frame's page out, which starts the loads of the fonts its text needs, then reads how far the
  # page has got. A synchronous script, polled, and not document.fonts.ready through evaluate_async_script, which the card
  # image helpers gave up after it dropped replies (#127).
  SETTLE_STATE = <<~JS.freeze
    (() => {
      const doc = document.getElementById("narrow").contentDocument
      doc.documentElement.getBoundingClientRect()
      return [ doc.readyState, doc.fonts.status ]
    })()
  JS

  # Loads path in a width × height frame, waits for the ready selector inside it and for its page to settle (see
  # wait_for_narrow_frame_to_settle) and returns
  # [the frame's innerWidth, whether its page fits without horizontal scrolling (see narrow_frame_fits?)].
  #
  # @param path [String] the page to load, on the current origin
  # @param width [Integer] the frame's width in px (its innerWidth, scrollbar included)
  # @param ready [String] a CSS selector that must be present in the frame before it is measured
  # @param height [Integer] the frame's height in px; shorter than the page, the frame draws a vertical scrollbar
  # @param wait [Numeric] the seconds the page is given to settle, spent in full only when it never does
  # @return [Array(Integer, Boolean)] the frame's innerWidth and whether its page fits
  # @raise [Capybara::ExpectationNotMet] when the page has not settled after wait seconds
  def open_in_narrow_frame(path, width:, ready:, height: 800, wait: 30)
    page.execute_script(<<~JS, path, width, height)
      document.getElementById("narrow")?.remove()
      const frame = document.createElement("iframe")
      frame.id = "narrow"
      frame.style.cssText = `position:fixed;top:0;left:0;width:${arguments[1]}px;height:${arguments[2]}px;border:0;z-index:2147483647`
      frame.src = arguments[0]
      document.body.append(frame)
    JS
    within_narrow_frame { find(ready) }
    wait_for_narrow_frame_to_settle(path, wait)
    [ page.evaluate_script("document.getElementById('narrow').contentWindow.innerWidth"), narrow_frame_fits? ]
  end

  # Loads path in a frame whose viewport (its documentElement.clientWidth) is viewport px wide, the way a phone of that width is:
  # open_in_narrow_frame's width includes the frame's classic scrollbar, so a "360px" frame there lays a page out in 345px or 348px.
  # The frame is the viewport plus the scrollbar it draws, measured (about 15px on a Mac, 12px on the Linux runner) and reopened
  # once if the first guess was wrong. A page shorter than the frame has no scrollbar and gets a frame exactly viewport px wide.
  #
  # It does not raise: when the reopened page gains or loses its scrollbar the viewport it got differs, so the caller asserts the
  # width it returns.
  #
  # @param path [String] the page to load, on the current origin
  # @param viewport [Integer] the width the page is laid out in, in px
  # @param ready [String] a CSS selector that must be present in the frame before it is measured
  # @param height [Integer] the frame's height in px
  # @return [Integer] the viewport the frame got, for the example to assert
  def open_in_viewport_frame(path, viewport:, ready:, height: 800)
    width = viewport + 15
    2.times do
      open_in_narrow_frame(path, width:, ready:, height:)
      scrollbar = within_narrow_frame { page.evaluate_script("window.innerWidth - document.documentElement.clientWidth") }
      break if viewport + scrollbar == width

      width = viewport + scrollbar
    end
    within_narrow_frame { page.evaluate_script("document.documentElement.clientWidth") }
  end

  # Whether the page the driver is in (the top page, or the frame's inside within_narrow_frame) fits without horizontal
  # scrolling, measured now. The one measure of sideways overflow, so a check never has to write it again (#318).
  #
  # The page's scrollWidth is compared with the documentElement's clientWidth, the width the layout has, and not with
  # innerWidth: innerWidth includes a vertical scrollbar (classic in system specs, #271, about 15px on a Mac and 12px on
  # CI), which the page has whenever it is taller than its window or frame, so a page scrolling sideways by up to that
  # much would pass.
  #
  # @return [Boolean]
  def page_fits_sideways?
    page.evaluate_script("document.documentElement.scrollWidth <= document.documentElement.clientWidth")
  end

  # Whether the page in the narrow frame fits without horizontal scrolling, measured now (see page_fits_sideways?).
  # Call it from the top page, outside within_narrow_frame, which it enters itself.
  #
  # @return [Boolean]
  def narrow_frame_fits?
    within_narrow_frame { page_fits_sideways? }
  end

  def within_narrow_frame(&)
    within_frame("narrow", &)
  end

  private

  # Waits, with no sleep of its own, until the frame's load event has fired, so every stylesheet applies, and no web font is
  # loading. The ready selector is found as soon as its element is parsed, which can be before either, and a layout measured
  # then is one the reader never sees (#544). The bound is far above what a local page needs, because it must not turn a
  # loaded CI runner's slow font into a failure; a page that still hasn't settled raises rather than being measured.
  def wait_for_narrow_frame_to_settle(path, seconds)
    page.document.synchronize(seconds) do
      ready_state, fonts = page.evaluate_script(SETTLE_STATE)
      next if ready_state == "complete" && fonts == "loaded"

      raise Capybara::ExpectationNotMet, "#{path} had not settled after #{seconds} s: readyState #{ready_state}, fonts #{fonts}"
    end
  end
end

RSpec.configure do |config|
  config.include NarrowFrame, type: :system
end

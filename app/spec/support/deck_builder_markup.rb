# Spec 164: the deck builder's component markup, the one source the documents and previews copy, and the way a browser
# example puts it into a real page. No view renders it yet.
module DeckBuilderMarkup
  # The classes spec 164 introduces. A task adds its own as it adds their rules; the guard scopes every selector to them.
  CLASSES = %w[c-topull c-toget].freeze

  # Puts a build screen into the page the driver is in, each part where the layout has it: the app bar replaced, `main`
  # refilled, the foot bar between `main` and the footer, `c-shell--build` on the body. Changes the page in place.
  #
  # @param main [String] the markup of `main`
  # @param appbar [String, nil] a whole `header.c-appbar`, or nil to keep the page's
  # @param bar [String] a whole `div.c-buildbar`, or ""
  # @return [void]
  def build_host(main:, appbar: nil, bar: "")
    page.execute_script(<<~JS, main, appbar, bar)
      const [main, appbar, bar] = arguments
      document.body.classList.add("c-shell--build")
      if (appbar) document.querySelector("header.c-appbar").outerHTML = appbar
      const el = document.querySelector("main")
      el.className = "c-main c-page"
      el.innerHTML = main
      document.querySelector(".c-buildbar")?.remove()
      el.insertAdjacentHTML("afterend", bar)
    JS
  end

  # Runs the block inside a frame whose viewport is exactly viewport × height, holding the parts {#build_host} takes. The
  # frame draws no scrollbar, so media queries (which count one) and the layout see the same width: 639 is a phone to both.
  #
  # @param viewport [Integer] the frame's width in px, media and layout alike
  # @param height [Integer] the frame's height in px
  # @return [Object] the block's value
  def in_build(viewport, height = 844, **parts)
    visit locations_path
    open_in_narrow_frame(locations_path, width: viewport, height:, ready: "main")
    within_narrow_frame do
      build_host(**parts)
      page.execute_script("document.documentElement.style.scrollbarWidth = 'none'")
      expect(evaluate("return [window.innerWidth, document.documentElement.clientWidth]")).to eq([ viewport, viewport ])
      yield
    end
  end

  # The WCAG contrast ratio of two computed colours.
  #
  # @param first [String] "rgb(r, g, b)"
  # @param second [String] "rgb(r, g, b)"
  # @return [Float] 1.0 to 21.0
  def contrast(first, second)
    light, dark = [ first, second ].map { luminance(it) }.sort.reverse
    (light + 0.05) / (dark + 0.05)
  end

  private

  def luminance(rgb)
    red, green, blue = rgb.scan(/[\d.]+/).first(3).map do |value|
      channel = value.to_f / 255
      channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055)**2.4
    end
    0.2126 * red + 0.7152 * green + 0.0722 * blue
  end
end

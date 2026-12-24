# What a system example about the design system's CSS needs to read from the browser: a computed style, a token as the
# theme resolves it, an element's box. The one home of these probes: every example group that proves the design system's
# CSS includes this module rather than writing its own. Every method works on the page the driver is in, so inside
# `within_narrow_frame` it reads the frame.
module DesignSystemProbe
  # Pins the page's theme, as the app's `data-theme` does.
  #
  # @param name [String] "light" or "dark"
  # @return [void]
  def theme(name) = page.execute_script("document.documentElement.dataset.theme = #{name.to_json}")

  # Adds markup at the end of the page's `main`.
  #
  # @param html [String] the markup
  # @return [void]
  def add_to_main(html) = page.execute_script("document.querySelector('main').insertAdjacentHTML('beforeend', arguments[0])", html)

  # Runs a script body in the page and returns what it returns.
  #
  # @param script [String] statements, ending in `return …` when a value is wanted
  # @return [Object] the script's value, as Selenium converts it
  def evaluate(script) = page.evaluate_script("(() => { #{script} })()")

  # The computed values of one element, by CSS property name, in the order asked.
  #
  # @param selector [String] a CSS selector; the first match is read
  # @param properties [Array<String>] property names, as CSS writes them ("border-top-width")
  # @return [Array<String>] the computed values
  def computed(selector, *properties)
    evaluate(<<~JS)
      const style = getComputedStyle(document.querySelector(#{selector.to_json}))
      return #{properties.to_json}.map((name) => style.getPropertyValue(name))
    JS
  end

  # A colour token as the browser resolves it for the current theme.
  #
  # @param name [String] the custom property, with its dashes ("--ink-muted")
  # @return [String] "rgb(r, g, b)", or "rgba(r, g, b, a)" for a token with an alpha
  def token(name)
    evaluate(<<~JS)
      const probe = document.createElement("span")
      probe.style.color = "var(#{name})"
      document.body.append(probe)
      const value = getComputedStyle(probe).color
      probe.remove()
      return value
    JS
  end

  # An element's border box in viewport pixels.
  #
  # @param selector [String] a CSS selector; the first match is measured
  # @return [Hash{String => Float}] "left", "top", "right", "bottom", "width", "height"
  def box(selector)
    evaluate(<<~JS)
      const rect = document.querySelector(#{selector.to_json}).getBoundingClientRect()
      return { left: rect.left, top: rect.top, right: rect.right, bottom: rect.bottom, width: rect.width, height: rect.height }
    JS
  end

  # Which logo the header draws: whether the wordmark and the mark are displayed (spec 057 decision 19, spec 092 decision 14).
  #
  # @return [Hash{String => Boolean}] "wordmark" and "mark", each true when it is displayed; read in the page the driver is in
  def logo
    evaluate(<<~JS)
      const shown = (selector) => getComputedStyle(document.querySelector(selector)).display !== "none"
      return { wordmark: shown(".c-appbar__wordmark"), mark: shown(".c-appbar__mark") }
    JS
  end

  # Clones the header's first link once per name, after it: sections the app does not have. It builds the seven-link and
  # nine-link headers that show a fit measure can fail; a case that needs fewer than the live six removes links instead.
  # Changes the page in place.
  #
  # @param names [Array<String>] the text of each added link, in order
  # @return [void]
  def add_nav_links(*names)
    page.execute_script(<<~JS, names)
      const first = document.querySelector(".c-appbar__nav a")
      let anchor = first
      for (const name of arguments[0]) {
        const copy = first.cloneNode(true)
        copy.textContent = name
        copy.removeAttribute("aria-current")
        anchor.after(copy)
        anchor = copy
      }
    JS
  end

  # How the header's links and account menu sit: link count, how many distinct tops (1 is one line), whether every link
  # ends inside the nav, whether the nav ends before the account menu starts (true by the row's own layout), whether the
  # account menu ends inside the bar, and whether the page scrolls sideways. Extra links push the account menu out of the
  # bar, which is what the control looks for.
  #
  # @return [Hash{String => Object}] "links" (Integer), "lines" (Integer), "inside", "beforeAccount", "accountInside" and
  #   "scrolls" (Booleans); read in the page the driver is in
  def header_fit
    evaluate(<<~JS)
      const nav = document.querySelector(".c-appbar__nav"), box = nav.getBoundingClientRect()
      const links = [ ...nav.querySelectorAll("a") ]
      const actions = document.querySelector(".c-appbar__actions").getBoundingClientRect()
      const bar = document.querySelector(".c-appbar"), barStyle = getComputedStyle(bar)
      const barEnd = bar.getBoundingClientRect().right - parseFloat(barStyle.paddingRight)
      return { links: links.length, lines: new Set(links.map((el) => Math.round(el.getBoundingClientRect().top))).size,
               inside: links.every((el) => el.getBoundingClientRect().right <= box.right + 0.5),
               beforeAccount: box.right <= actions.left, accountInside: actions.right <= barEnd + 0.5,
               scrolls: document.documentElement.scrollWidth > document.documentElement.clientWidth }
    JS
  end

  # Whether the header holds: one line of links, every link inside the nav, the nav before the account menu, the account
  # menu inside the bar, and no sideways page scroll.
  #
  # @param found [Hash{String => Object}] what {#header_fit} returned
  # @return [Boolean] true when all of it holds
  def header_fits?(found) = found["lines"] == 1 && found["inside"] && found["beforeAccount"] && found["accountInside"] && !found["scrolls"]

  # Inserts markup where the collection switch goes: before the layout's `div#status`, a sibling before `main`.
  #
  # @param html [String] the markup
  # @return [void]
  def insert_before_status(html) = page.execute_script("document.getElementById('status').insertAdjacentHTML('beforebegin', arguments[0])", html)

  # Replaces what the layout's `div#status` holds, as a flash does.
  #
  # @param html [String] the status message's markup
  # @return [void]
  def fill_status(html) = page.execute_script("document.getElementById('status').innerHTML = arguments[0]", html)

  # Adds a style rule after the page's stylesheets: how an example takes a rule away to show its measure can fail.
  #
  # @param css [String] the rule
  # @return [void]
  def add_style(css) = page.execute_script("const s = document.createElement('style'); s.textContent = arguments[0]; document.head.append(s)", css)

  # Where an element's content ends: its right edge less its right padding, which is what a long word must stay inside.
  #
  # @param selector [String] a CSS selector; the first match is read
  # @return [Float] viewport pixels
  def content_right(selector = "main") = box(selector)["right"] - computed(selector, "padding-right").first.to_f

  # Clears the host page so its own rules cannot answer the examples: the Locations page's `c-locations` class gives every
  # `.c-btn` and `.c-input` a 44px floor, which would pass a size example without the new rule, and its own `.c-form` and
  # `.c-pagehead` would match an unscoped selector. In a narrow frame the same call runs inside the frame.
  #
  # @param classes [String] the classes `main` keeps, so the page's own rules answer the way a real page's do
  # @return [void]
  def blank_host(classes: "c-main c-page")
    page.execute_script(<<~JS, classes)
      const main = document.querySelector("main")
      main.className = arguments[0]
      main.replaceChildren()
    JS
  end

  # `html` inside a wrapper of a set width: a container query answers the wrapper, not the window. A table's wrapper is
  # `container: "collection"`.
  #
  # @param width [Integer] the wrapper's width in pixels
  # @param html [String] the markup to wrap
  # @param container [String] the container class's name after `c-` ("page" or "collection")
  # @return [String] the wrapped markup
  def wrap(width, html, container: "page") = %(<div class="c-#{container}" style="width:#{width}px">#{html}</div>)

  # The first family of the `--font-mono` token, as the browser spells it in a computed `font-family`.
  #
  # @return [String] the family's name, without quotes
  def mono_family = evaluate('return getComputedStyle(document.documentElement).getPropertyValue("--font-mono")').split(",").first.strip.delete("\"'")
end

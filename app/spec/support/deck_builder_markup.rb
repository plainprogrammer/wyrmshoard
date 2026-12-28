# Spec 164: the deck builder's component markup, the one source the documents and previews copy, and the way a browser
# example puts it into a real page. No view renders it yet.
module DeckBuilderMarkup
  # The classes spec 164 introduces. A task adds its own as it adds their rules; the guard scopes every selector to them.
  CLASSES = %w[
    c-topull c-toget
    c-shell--build c-appbar--build c-appbar__title c-appbar__heading c-appbar__sub c-appbar__done
    c-build c-build--one c-build--bare c-build--adding c-build__head c-build__title c-build__sub c-build__headcuts c-build__actions c-build__side
    c-build__shape c-build__tools c-build__zones c-build__pull c-build__needed c-cuts
    c-buildsum c-buildsum--compact c-buildsum__count c-buildsum__more c-buildsum__text c-buildsum__split c-buildsum__facts c-buildsum__other c-curve--mini
    c-zonetabs c-zonetabs__count c-buildzone c-buildzone__head c-buildzone__title c-buildzone__count c-buildzone__add
    c-buildbar c-buildbar__card c-buildbar__cuts c-lastaction c-lastaction__text
    c-buildgroup c-buildrows c-buildrow c-buildrow__top c-buildrow__who c-buildrow__name c-buildrow__meta c-buildrow__set c-buildrow__free
    c-buildrow__actions c-buildrow__moves c-buildrow__move c-buildrow__long c-buildrow__short c-stepper c-stepper__count
    c-buildfind c-buildfind__zone c-buildfind__deck c-buildgrid c-buildtile c-buildtile__media c-buildtile__name c-buildtile__meta
    c-buildtile__actions
    c-onecard c-onecard--swipe c-onecard__row c-onecard__item c-onecard__item--none c-onecard__media c-onecard__caption
    c-onecard__prev c-onecard__next c-onecard__text c-onecard__name c-onecard__meta c-onecard__where
    c-addcards c-addcards__head c-addcards__title c-addcards__close c-addcards__dest c-addcards__search c-addcards__group
    c-addcards__results c-result c-result__media c-result__body c-result__name c-result__set c-result__has c-result__actions
    c-result__dots c-result__more
    c-pull c-pull__title c-pull__deck c-pull__counts c-pull__note c-pull__place c-pull__rows c-pull__row c-pull__what
    c-pull__name c-pull__meta c-pull__has c-pull__foot
  ].freeze

  # The icons the markup draws, as the previews write them.
  BACK_ICON = %(<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" ) +
    %(stroke-linejoin="round" aria-hidden="true"><path d="M15 5l-7 7 7 7"/></svg>)
  NEXT_ICON = %(<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" ) +
    %(stroke-linejoin="round" aria-hidden="true"><path d="M9 5l7 7-7 7"/></svg>)
  PLUS_ICON = %(<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" ) +
    %(stroke-linejoin="round" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg>)

  CROSS_ICON = %(<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" ) +
    %(stroke-linejoin="round" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg>)

  # The sample curve, [owned, not held] for mana value 0 to 6+: 51 owned and 11 not held (4 proxy, 7 planned).
  CURVE = [ [ 2, 0 ], [ 8, 1 ], [ 14, 2 ], [ 12, 3 ], [ 7, 2 ], [ 4, 2 ], [ 4, 1 ] ].freeze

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

  # The tag for proxies, as `ProxyTag` draws it, for the examples that set it beside the plan tags.
  #
  # @param count [Integer, String] the number of proxies, as shown
  # @return [String] the tag's markup
  def proxy_tag(count) = %(<span class="c-proxy">Proxy <b>#{count}</b></span>)

  # The tag for copies still to be fetched from where they are (`PlanTags`).
  #
  # @param count [Integer, String] how many, as shown; a count of zero draws no tag, so never pass it
  # @return [String] the tag's markup
  def topull_tag(count) = %(<span class="c-topull">To pull <b>#{count}</b></span>)

  # The tag for copies the collector doesn't have yet (`PlanTags`).
  #
  # @param count [Integer, String] how many, as shown; a count of zero draws no tag, so never pass it
  # @return [String] the tag's markup
  def toget_tag(count) = %(<span class="c-toget">To get <b>#{count}</b></span>)

  # The three kinds of slot not held, side by side on each surface they are drawn on: page, raised and sunken.
  #
  # @return [String] three `p.plan-tags`, one a surface
  def plan_tags
    %w[surface surface-raised surface-sunken].map do |surface|
      %(<p class="plan-tags" style="margin:0;padding:var(--space-2);background:var(--#{surface})">#{proxy_tag(1)} #{topull_tag(1)} #{toget_tag(2)}</p>)
    end.join
  end

  # Build mode's app bar (`BuildMode`): the back arrow, the deck's name and what is being done on a phone, the six links
  # from 640px, and "Done" on a phone. The name is hidden from assistive technology: the page's heading says it.
  #
  # @param deck [String] the deck's name, or a sub-page's title
  # @param sub [String] the line under it ("Building · Commander")
  # @param done [Boolean] false on a sub-page, whose way out is the back arrow
  # @param back [String] where the back arrow leads, for its name: the deck, on a sub-page too
  # @return [String] a whole `header.c-appbar`
  def build_appbar(deck:, sub:, done: true, back: deck)
    <<~HTML
      <header class="c-appbar c-appbar--detail c-appbar--build">
        <a class="c-btn c-btn--ghost c-btn--icon c-appbar__back" href="#" aria-label="Back to #{back}">#{BACK_ICON}</a>
        #{appbar_brand}
        <div class="c-appbar__title" aria-hidden="true"><span class="c-appbar__heading">#{deck}</span><span class="c-appbar__sub">#{sub}</span></div>
        <nav class="c-appbar__nav" aria-label="Main"><a href="#">Collection</a><a href="#" aria-current="page">Decks</a><a href="#">Search</a><a href="#">Scan</a><a href="#">Locations</a><a href="#">Wishlist</a></nav>
        <div class="c-appbar__actions">
          <a class="c-btn c-btn--primary c-btn--sm c-btn--icon c-appbar__add" href="#" aria-label="Add items">#{PLUS_ICON}</a>
          <details class="c-menu" data-controller="menu"><summary class="c-avatar" aria-label="Account: James">J</summary>
            <div class="c-menu__list"><a class="c-menu__item" href="#">Household</a><a class="c-menu__item" href="#">Currency</a></div></details>
          #{%(<a class="c-btn c-btn--ghost c-appbar__done" href="#">Done</a>) if done}
        </div>
      </header>
    HTML
  end

  # Build mode's `main`: the page head, the count block with the shape panel, the zone tabs, the find and switch row,
  # Add cards, the zones and the pull list's line (`BuildMode`). The layout places them by the page container's width.
  #
  # @param deck [String] the deck's name
  # @param place [String, nil] where cuts go, or nil when none is set
  # @param zones [Array<Hash>] a `{ key:, name:, count_text:, tab_count:, body: }` for each zone, in order
  # @param current [String] the key of the zone on screen
  # @param mods [String] modifier classes of `c-build` ("c-build--one")
  # @param summary [String] the count block ({#build_summary})
  # @param shape [String] the collectible's panel ({#build_shape}), or "" for a collectible with none
  # @param tools [String] the find box and view switch, or ""
  # @param add_cards [String] the Add cards section, or ""
  # @param pull [Boolean] whether there is something to pull or get, and so a line that leads to the list
  # @return [String] the `div.c-build`
  def build_screen(deck:, place:, zones:, current:, mods: "", summary: build_summary, shape: build_shape, tools: "", add_cards: "", pull: true)
    sections = zones.map { zone(it[:key], it[:name], it[:count_text], it[:body], current: it[:key] == current) }.join
    <<~HTML
      <div class="#{[ "c-build", mods.presence ].compact.join(" ")}">
        #{build_head(deck, place)}
        <div class="c-build__actions"><a class="c-btn c-btn--secondary" href="#">Check deck</a><a class="c-btn c-btn--primary" href="#">Done</a></div>
        <div class="c-build__side">#{summary}#{%(<aside class="c-build__shape">#{shape}</aside>) if shape.present?}</div>
        <nav class="c-zonetabs" aria-label="Zones">#{zones.map { zone_tab(it, current: it[:key] == current) }.join}</nav>
        #{%(<div class="c-build__tools">#{tools}</div>) if tools.present?}
        #{add_cards}
        <div class="c-build__zones">#{sections}</div>
        #{%(<a class="c-build__pull" href="#">Pull list: 3 to pull, 1 to get</a>) if pull}
      </div>
    HTML
  end

  # One zone: its head (a column's from 992px, for assistive technology under it, where the tabs name the zone), its cards
  # or its empty sentence, and the field that starts a search for a card to add to it (from 640px of the viewport).
  #
  # @param key [String] the zone's key, used in the heading's id
  # @param name [String] the zone's name
  # @param count_text [String] what the head says beside the name ("19 cards", "62 of 99")
  # @param body [String] the rows, the grid, one card or {#zone_empty}
  # @param current [Boolean] whether this is the zone on screen
  # @return [String] a `section.c-buildzone`
  def zone(key, name, count_text, body, current: false)
    <<~HTML
      <section class="c-buildzone#{" is-current" if current}" aria-labelledby="zone-#{key}-title">
        <div class="c-buildzone__head"><h2 class="c-buildzone__title" id="zone-#{key}-title">#{name}</h2><span class="c-buildzone__count">#{count_text}</span></div>
        #{body}
        <form class="c-buildzone__add"><label class="c-input"><input type="search" aria-label="Add a card to #{name}" placeholder="Add a card to #{name}"></label><button class="c-btn c-btn--primary">Search</button></form>
      </section>
    HTML
  end

  # The sentence a zone with no card shows in place of its rows or tiles.
  #
  # @param name [String] the zone's name
  # @return [String] the paragraph
  def zone_empty(name) = %(<p class="c-zone__empty">No cards in #{name} yet.</p>)

  # Three sample zones, for a screen whose content is not the subject: Considering (the one on screen), Main and Commander.
  #
  # @param body [String] what Considering holds
  # @param rest [String] what the other two hold
  # @return [Array<Hash>] the `zones:` of {#build_screen}
  def sample_zones(body, rest: body)
    [ { key: "considering", name: "Considering", count_text: "1,234 cards", tab_count: "1,234", body: },
      { key: "main", name: "Main", count_text: "62 of 99", tab_count: "62", body: rest },
      { key: "commander", name: "Commander", count_text: "1 of 1", tab_count: "1", body: rest } ]
  end

  # The count block (`BuildMode`): the deck's main count against the format's target, then the split, the average and what
  # is left, and the small curve. One element in both layouts; compact is one line under 992px.
  #
  # @param compact [Boolean] the form of the Cards and One card views
  # @param count [String] the main count
  # @param of [String, nil] the format's target, or nil when it has none
  # @param togo [String, nil] "37 to go", "4 over", or nil when there is nothing to say
  # @return [String] the `div.c-buildsum`
  def build_summary(compact: false, count: "62", of: "99", togo: "37 to go")
    <<~HTML
      <div class="c-buildsum#{" c-buildsum--compact" if compact}">
        <p class="c-buildsum__count"><b>Main</b> #{count}#{" <b>of</b> #{of}" if of}</p>
        <div class="c-buildsum__more">
          <div class="c-buildsum__text">
            <p class="c-buildsum__split">51 owned · 4 proxy · 7 planned</p>
            <p class="c-buildsum__facts">#{[ "avg 3.1", togo ].compact.join(" · ")}</p>
            <p class="c-buildsum__other">Commander 1 of 1</p>
          </div>
          #{mini_curve}
        </div>
      </div>
    HTML
  end

  # The summary's small curve: the `DeckShape` curve with a count over each column, a caption naming the two fills, and a
  # text alternative that reads every mana value. The hatched part is every slot not held.
  #
  # @return [String] the `div.c-curve--mini`
  def mini_curve
    label = "Mana curve of Main: #{curve_reading}. Hatched means not held: proxies and planned cards."
    %(<div class="c-curve c-curve--mini">#{curve_chart(label)}<p class="c-curve__avg">solid owned, hatched not yet</p></div>)
  end

  # The collectible's panel beside the columns: the `DeckShape` parts with no title of their own, the legend's hatched
  # entry reading "Not held", and a last part that leads to the pull list.
  #
  # @return [String] the `section.c-shape`
  def build_shape
    <<~HTML
      <section class="c-shape c-shape--bare" aria-label="Deck shape">
        <div class="c-shape__part"><h3 class="c-shape__heading">Mana curve</h3>
          <div class="c-curve">#{curve_chart("Mana curve of Main: #{curve_reading}. Average mana value 3.1. Hatched means not held: proxies and planned cards.")}
            <ul class="c-curve__legend"><li><span class="c-curve__swatch c-curve__swatch--owned"></span>Owned 51</li><li><span class="c-curve__swatch c-curve__swatch--proxy"></span>Not held 11</li></ul>
            <p class="c-curve__avg">Average mana value <b>3.1</b></p>
          </div></div>
        <div class="c-shape__part"><h3 class="c-shape__heading">Card types</h3>
          <ul class="c-types"><li><span>Lands</span><span class="c-types__n">36</span><span class="c-types__proxy"></span></li><li><span>Creatures</span><span class="c-types__n">26</span><span class="c-types__proxy">4 proxy</span></li></ul></div>
        <div class="c-shape__part"><h3 class="c-shape__heading">Mana symbols</h3>
          <ul class="c-manabar" role="img" aria-label="Coloured mana symbols in Main: blue 44, green 36"><li class="c-manabar__seg c-manabar__seg--u" style="--n:44"><span>U 44</span></li><li class="c-manabar__seg c-manabar__seg--g" style="--n:36"><span>G 36</span></li></ul>
          <p class="c-manacap"><span class="c-manacap__item">Blue 44 · 55% ·</span> <span class="c-manacap__item">Green 36 · 45%</span></p></div>
        <div class="c-shape__part"><h3 class="c-shape__heading">Still needed</h3><a class="c-build__needed" href="#">Pull list: 3 to pull, 1 to get</a></div>
      </section>
    HTML
  end

  # The bar at the foot, a part of the shell after `main` (`BuildMode`): the last action, One card's buttons and, on a
  # phone, where cuts go with "Add cards". Each is one line.
  #
  # @param action [String] what was last done, or "" for none; the status region stays, empty
  # @param place [String, nil] where cuts go, or nil when none is set
  # @param card [String] One card's buttons, or ""
  # @param cuts [Boolean] false on a screen that cuts nothing
  # @return [String] the `div.c-buildbar`
  def build_bar(action: "", place: "Bulk box 2", card: "", cuts: true)
    last = %(<p class="c-lastaction__text">#{action}</p><button type="button" class="c-btn c-btn--ghost c-btn--sm">Undo</button>) if action.present?
    buttons = %(<div class="c-buildbar__card">#{card}</div>) if card.present?
    %(<div class="c-buildbar"><div class="c-lastaction" role="status">#{last}</div>#{buttons}#{cuts_line(place) if cuts}</div>)
  end

  # The tag for the household's copies a deck has borrowed, as `ProxyTag` draws it.
  #
  # @param count [Integer, String] how many, as shown
  # @return [String] the tag's markup
  def borrowed_tag(count) = %(<span class="c-borrowed">Borrowed <b>#{count}</b></span>)

  # One card of the List view (`BuildRow`). Every button's name ends with the card, its set and its number.
  #
  # @param name [String] the card's name
  # @param set [String] its set and number ("WAR · 159")
  # @param move [String] the zone the move button moves to
  # @param stepper [Integer, String, nil] the count of a several-copies format, or nil for a one-copy format
  # @param tags [String] the plan, proxy and borrowed tags, or ""
  # @param free [String, nil] where a free copy is, or nil
  # @param cost [String] the collectible's cost ({#mana_cost}), or ""
  # @param legal [String] the collectible's legality marker ({#legality_marker}), or ""
  # @return [String] the `li.c-buildrow`
  def build_row(name:, set:, move: "Main", stepper: nil, tags: "", free: nil, cost: "", legal: "")
    <<~HTML
      <li class="c-buildrow">
        <div class="c-buildrow__top">
          <div class="c-buildrow__who">
            <a class="c-buildrow__name" href="#">#{name}</a>
            <p class="c-buildrow__meta"><span class="c-buildrow__set">#{set}</span> #{tags} #{legal}</p>
            #{%(<p class="c-buildrow__free">#{free}</p>) if free}
          </div>
          #{cost}
        </div>
        <div class="c-buildrow__actions">#{stepper(name, set, stepper) if stepper}#{cut_button(name, set)}#{move_button(name, set, move)}</div>
      </li>
    HTML
  end

  # The find box and the view switch (`BuildTools`). The box is drawn twice and the layout shows one: it searches the zone
  # on screen under 992px of the page container, the whole deck from it.
  #
  # @param pressed [String] the view shown: "List", "Cards" or "One card"
  # @param zone [String] the name of the zone on screen
  # @return [String] the `div.c-buildfind`
  def build_tools(pressed: "List", zone: "Considering")
    views = [ "List", "Cards", "One card" ].map { %(<button type="button" aria-pressed="#{it == pressed}">#{it}</button>) }
    %(<div class="c-buildfind">#{find_form("c-buildfind__zone", "Find in #{zone}")}#{find_form("c-buildfind__deck", "Find in this deck")}) +
      %(<div class="c-seg" role="group" aria-label="View">#{views.join}</div></div>)
  end

  # One card of the Cards view (`DeckCardTile`). The image's place holds the card's name where there is no image.
  #
  # @param name [String] the card's name
  # @param set [String] its set and number
  # @param move [String] the zone the move button moves to
  # @param stepper [Integer, String, nil] the count of a several-copies format, or nil for a one-copy format
  # @param tags [String] the plan, proxy and borrowed tags, or ""
  # @return [String] the `li.c-buildtile`
  def card_tile(name:, set:, move:, stepper: nil, tags: "")
    <<~HTML
      <li class="c-buildtile">
        <div class="c-tile__media c-buildtile__media" aria-hidden="true"><span class="c-tile__missing">#{name}</span></div>
        <a class="c-buildtile__name" href="#">#{name}</a>
        <p class="c-buildtile__meta"><span>#{set}</span> #{tags}</p>
        #{stepper(name, set, stepper) if stepper}
        <div class="c-buildtile__actions">#{cut_button(name, set)}<button type="button" class="c-btn c-btn--secondary">To #{move}#{of_card(name, set)}</button></div>
      </li>
    HTML
  end

  # A zone's tiles.
  #
  # @param tiles [Array<String>, String] the tiles ({#card_tile})
  # @return [String] the `ul.c-buildgrid`
  def card_grid(tiles) = %(<ul class="c-buildgrid">#{Array(tiles).join}</ul>)

  # The One card view's content (`OneCard`): the card between its neighbours, then Previous, the name, set, tags and
  # position, and Next. The row does not scroll until the building feature's script turns `c-onecard--swipe` on, so until
  # then Previous and Next are links to the neighbouring card, each a disabled button at its end.
  #
  # @param name [String] the card's name
  # @param set [String] its set and number
  # @param tags [String] the plan, proxy and borrowed tags, or ""
  # @param where [String] the position, after where a free copy is when there is one ("card 12 of 48")
  # @param before [String, nil] the name of the card before, or nil at the start
  # @param after [String, nil] the name of the card after, or nil at the end
  # @param zone [String] the name of the zone on screen
  # @param swipe [Boolean] whether script has turned scrolling on
  # @return [String] the `div.c-onecard`
  def one_card(name:, set:, tags:, where:, before: "Eternal Witness", after: "Doubling Season", zone: "Considering", swipe: false)
    current = %(<li class="c-onecard__item is-current">#{card_face(name)}</li>)
    <<~HTML
      <div class="c-onecard#{" c-onecard--swipe" if swipe}">
        <ul class="c-onecard__row" aria-label="Cards in #{zone}">#{neighbour(before)}#{current}#{neighbour(after)}</ul>
        <div class="c-onecard__caption">
          #{card_step("prev", "Previous card", BACK_ICON, at_end: before.nil?)}
          <div class="c-onecard__text"><h3 class="c-onecard__name">#{name}</h3><p class="c-onecard__meta"><span>#{set}</span> #{tags}</p><p class="c-onecard__where">#{where}</p></div>
          #{card_step("next", "Next card", NEXT_ICON, at_end: after.nil?)}
        </div>
      </div>
    HTML
  end

  # The buttons for the card on screen in One card, which {#build_bar} takes as `card:`.
  #
  # @param name [String] the card's name
  # @param set [String] its set and number
  # @param stepper [Integer, String, nil] the count of a several-copies format, or nil for a one-copy format
  # @return [String] Cut, the stepper and the move button
  def card_actions(name, set, stepper: nil)
    move = %(<button type="button" class="c-btn c-btn--primary">To Main#{of_card(name, set)}</button>)
    [ cut_button(name, set), (stepper(name, set, stepper) if stepper), move ].compact.join
  end

  # The Add cards section (`AddCards`): where cards go, the search field and its two scopes, then what was found in two
  # groups, each with its count and drawn only when it holds a result. It stands before `div.c-build__zones` in a
  # `c-build--adding` screen.
  #
  # @param free [Array<String>] the results with a free copy ({#result})
  # @param other [Array<String>] the results with none, or none owned
  # @param zone [String] the zone cards are added to
  # @param scope [String] the scope pressed: "My free copies" or "All cards"
  # @param query [String] what was searched for; with no result at all it is named in the sentence that says so
  # @return [String] the `section.c-addcards`
  def add_cards(free:, other:, zone: "Considering", scope: "All cards", query: "")
    scopes = [ "My free copies", "All cards" ].map { %(<button type="button" aria-pressed="#{it == scope}">#{it}</button>) }
    found = result_group("Free in your collection", free) + result_group("Not free or not owned", other)
    found = %(<p class="c-zone__empty">No cards match “#{query}”.</p>) if found.empty?
    <<~HTML
      <section class="c-addcards" aria-labelledby="addcards-title">
        <div class="c-addcards__head"><h2 class="c-addcards__title" id="addcards-title">Add cards</h2><button type="button" class="c-btn c-btn--ghost c-btn--sm c-addcards__close">Close</button></div>
        <p class="c-addcards__dest">Adding to <b>#{zone}</b> #{change_button("where cards are added")}</p>
        <form class="c-addcards__search"><label class="c-input"><input type="search" aria-label="Search cards" placeholder="Search cards" value="#{query}"></label></form>
        <div class="c-seg" role="group" aria-label="Search in">#{scopes.join}</div>
        #{found}
      </section>
    HTML
  end

  # One result of Add cards: the card, what the collector has of it, one first action and the others behind a menu.
  #
  # @param name [String] the card's name
  # @param set [String] its set and number
  # @param has [String] what the collector has of it ("1 free in Binder 2", "You own none.")
  # @param first [String] the first action: "Add my copy" where a copy is free, else "Plan it"
  # @param cost [String] the collectible's cost ({#mana_cost}), or ""
  # @return [String] the `li.c-result`
  def result(name:, set:, has:, first:, cost: "")
    <<~HTML
      <li class="c-result">
        <span class="c-result__media" aria-hidden="true"></span>
        <div class="c-result__body"><a class="c-result__name" href="#">#{name}</a><p class="c-result__set">#{set}</p><p class="c-result__has">#{has}</p></div>
        #{cost}
        <div class="c-result__actions">#{result_menu(name, set)}<button type="button" class="c-btn c-btn--primary">#{first}#{of_card(name, set)}</button></div>
      </li>
    HTML
  end

  # The pull list (`PullList`): both counts, what to pull grouped by the place it is in, then what to get, whose lines take
  # no action. With neither, one sentence and no group.
  #
  # @param places [Hash{String => Array<Hash>}] for each place, its `{ name:, set:, finish:, count: }` lines
  # @param to_get [Array<Hash>] the `{ name:, set:, count:, has: }` lines, `has` saying where a copy is or that there is none
  # @param deck [String] the deck's name
  # @return [String] the `div.c-pull`
  def pull_list(places:, to_get:, deck: "Atraxa counters")
    head = %(<h1 class="c-pull__title">Pull list</h1><p class="c-pull__deck"><a href="#">#{deck}</a></p>)
    return %(<div class="c-pull">#{head}<p class="c-zone__empty">Nothing to pull or get.</p></div>) if places.empty? && to_get.empty?

    pulling = copies(places.values.flatten)
    <<~HTML
      <div class="c-pull">
        #{head}
        <p class="c-pull__counts">#{pulling} <b>to pull</b> · #{copies(to_get)} <b>to get</b></p>
        #{%(<p class="c-pull__note">Grouped by where your free copies are.</p>) if places.any?}
        #{places.map { |place, lines| pull_group(place, copies(lines), lines.map { pull_row(it) }) }.join}
        #{pull_group("To get", copies(to_get), to_get.map { get_row(it) }) if to_get.any?}
      </div>
    HTML
  end

  # The pull list's foot bar: its one sentence and the way to scanning cards into the deck.
  #
  # @return [String] the `div.c-buildbar`
  def pull_bar
    %(<div class="c-buildbar"><div class="c-pull__foot"><p>Scanning a card into the deck clears its line too.</p>) +
      %(<a class="c-btn c-btn--primary" href="#">Scan into deck</a></div></div>)
  end

  # Every build mode screen with its real content, by name: what the size and keyboard examples go through. The List's
  # rows include the fullest there can be, One card's bar holds all three of its lines, and Add cards and the pull list are
  # their sub-pages.
  #
  # @return [Hash{String => Hash}] for each name, the parts {#build_host} takes
  def every_screen
    { "List" => list_parts, "Cards" => cards_parts, "One card" => one_card_parts,
      "Add cards" => adding_parts(add_cards(free: free_results, other: other_results), rest: sample_rows),
      "Pull list" => pull_parts(places: pull_places, to_get: pull_wanted) }
  end

  # Add cards' screen around its section (`AddCards`): the sub-page's app bar, the foot bar's last action and no cuts line.
  #
  # @param section [String] the Add cards section ({#add_cards})
  # @param rest [String] what each zone holds, beside the panel from 992px
  # @param mods [String] further modifier classes of `c-build` ("c-build--bare")
  # @param screen [Hash] anything else {#build_screen} takes, such as `shape: ""`
  # @return [Hash] the parts {#build_host} takes
  def adding_parts(section, rest:, mods: "", **screen)
    deck = "Atraxa counters"
    { appbar: build_appbar(deck: "Add cards", sub: "#{deck} · Building", done: false, back: deck),
      bar: build_bar(action: "Added Karn's Bastion to Considering.", cuts: false),
      main: build_screen(deck:, place: "Bulk box 2", zones: sample_zones(rest), current: "considering",
        mods: [ "c-build--adding", mods.presence ].compact.join(" "), tools: build_tools, add_cards: section, **screen) }
  end

  # The pull list's screen (`PullList`): the sub-page's app bar, the list and its foot line.
  #
  # @param places [Hash] what {#pull_list} takes
  # @param to_get [Array<Hash>] what {#pull_list} takes
  # @param deck [String] the deck's name
  # @return [Hash] the parts {#build_host} takes
  def pull_parts(places:, to_get:, deck: "Atraxa counters")
    { appbar: build_appbar(deck: "Pull list", sub: deck, done: false, back: deck), bar: pull_bar,
      main: pull_list(places:, to_get:, deck:) }
  end

  # Two sample results of Add cards with a free copy.
  #
  # @return [Array<String>] each an `li.c-result` ({#result})
  def free_results
    [ result(name: "Evolution Sage", set: "WAR · 159", has: "1 free in Binder 2", first: "Add my copy", cost: mana_cost("2", "G")),
      result(name: "Flux Channeler", set: "WAR · 52", has: "2 free in Bulk box 1", first: "Add my copy", cost: mana_cost("2", "U")) ]
  end

  # Two sample results of Add cards with no free copy: one whose copy a deck holds, one not owned.
  #
  # @return [Array<String>] each an `li.c-result` ({#result})
  def other_results
    [ result(name: "Thrummingbird", set: "C16 · 100", has: "Your 1 copy is in Izzet Tempo › Considering.", first: "Plan it", cost: mana_cost("1", "U")),
      result(name: "Contagion Engine", set: "SOM · 145", has: "You own none.", first: "Plan it", cost: mana_cost("6")) ]
  end

  # One "To pull" line, as {#pull_list} takes it.
  #
  # @return [Hash] `{ name:, set:, finish:, count: }`
  def pull_line(name, set, finish: "nonfoil", count: 1) = { name:, set:, finish:, count: }

  # The sample pull list's lines to pull, one of them of two copies.
  #
  # @return [Hash{String => Array<Hash>}] each place's lines ({#pull_line})
  def pull_places
    { "Binder 2" => [ pull_line("Evolution Sage", "WAR · 159"), pull_line("Karn's Bastion", "WAR · 248"), pull_line("Flux Channeler", "WAR · 52", finish: "foil") ],
      "Bulk box 1" => [ pull_line("Command Tower", "CMR · 350", count: 2) ] }
  end

  # The sample pull list's lines to get, one of a card a deck holds and one not owned.
  #
  # @return [Array<Hash>] the `to_get:` of {#pull_list}
  def pull_wanted
    [ { name: "Doubling Season", set: "2XM · 168", count: 1, has: "You own none." },
      { name: "Vorinclex, Monstrous Raider", set: "KHM · 199", count: 1, has: "Your 1 copy is in Izzet Tempo › Considering." } ]
  end

  # The count of one card in a zone with a button either side, for a format that allows several copies (`BuildRow`).
  #
  # @param name [String] the card's name
  # @param set [String] its set and number
  # @param count [Integer, String] how many, as shown
  # @param at_end [Boolean] whether no more can be added, so "One more" is disabled
  # @return [String] the `div.c-stepper`
  def stepper(name, set, count, at_end: false)
    %(<div class="c-stepper" role="group" aria-label="Copies of #{name}, #{set}">#{step_button("−", "One fewer: #{name}, #{set}")}) +
      %(<span class="c-stepper__count">#{count}</span>#{step_button("+", "One more: #{name}, #{set}", disabled: at_end)}</div>)
  end

  # A group of rows under its heading, the groups being the collectible's (`BuildRow`).
  #
  # @param title [String] the group's name
  # @param count [Integer, String] how many cards it holds
  # @param rows [Array<String>, String] the rows ({#build_row})
  # @return [String] the `h3.c-buildgroup` and the `ul.c-buildrows`
  def build_group(title, count, rows)
    %(<h3 class="c-buildgroup">#{title} <span>#{count}</span></h3><ul class="c-buildrows">#{Array(rows).join}</ul>)
  end

  # The fullest row there can be: a 60-character name and place with no space, every tag at 1,234, the marker, a long cost and
  # a stepper at the cap.
  #
  # @return [String] the `li.c-buildrow`
  def worst_case_row
    build_row(name: "x" * 60, set: "WAR · 159", move: "Considering", stepper: "9,999", cost: mana_cost(*%w[6 G G U U U]),
      tags: [ proxy_tag("1,234"), topull_tag("1,234"), toget_tag("1,234"), borrowed_tag("1,234") ].join(" "),
      legal: legality_marker("Not legal"), free: "1,234 free in #{"y" * 60}")
  end

  # A collectible's cost, as `ManaCost` draws it.
  #
  # @param symbols [Array<String>] a number or one of W, U, B, R, G for each pip
  # @return [String] the `span.c-cost`
  def mana_cost(*symbols)
    pips = symbols.map { %(<span class="c-mana#{" c-mana--#{it.downcase}" unless it.match?(/\A\d/)}" aria-hidden="true">#{it}</span>) }
    %(<span class="c-cost" role="img" aria-label="Mana cost: #{symbols.join(", ")}">#{pips.join}</span>)
  end

  # A collectible's marker for a card the deck's format doesn't allow, as `DeckPage` draws it.
  #
  # @param word [String] "Banned", "Not legal"
  # @return [String] the `span.c-legal`
  def legality_marker(word) = %(<span class="c-legal c-legal--no">#{CROSS_ICON}#{word}</span>)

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

  # The parts of a build screen whose every zone holds `body`: the app bar, the page and the foot bar.
  def screen_parts(body, action: "Cut Evolution Sage to Bulk box 2.", card: "", **screen)
    deck = "Atraxa counters"
    { appbar: build_appbar(deck:, sub: "Building · Commander"), bar: build_bar(action:, card:),
      main: build_screen(deck:, place: "Bulk box 2", zones: sample_zones(body), current: "considering", **screen) }
  end

  # A group of the rows a List view holds: several copies and one, with a free copy and tags, and the fullest row.
  def sample_rows
    build_group("Creatures", 3, [ build_row(name: "Evolution Sage", set: "WAR · 159", stepper: 4, tags: topull_tag(1), free: "1 free in Binder 2", cost: mana_cost("2", "G")),
      build_row(name: "Flux Channeler", set: "WAR · 52", tags: toget_tag(1), cost: mana_cost("2", "U")), worst_case_row ])
  end

  def list_parts = screen_parts(sample_rows, tools: build_tools)

  def cards_parts
    tiles = [ card_tile(name: "x" * 60, set: "WAR · 159", move: "Considering", stepper: "9,999", tags: proxy_tag(1)),
      card_tile(name: "Eternal Witness", set: "UMA · 163", move: "Main"), card_tile(name: "Deepglow Skate", set: "CM2 · 39", move: "Main") ]
    screen_parts(card_grid(tiles), tools: build_tools(pressed: "Cards"), summary: build_summary(compact: true))
  end

  def one_card_parts
    body = one_card(name: "Evolution Sage", set: "WAR · 159", tags: topull_tag(1), where: "1 free in Binder 2 · card 12 of 48")
    screen_parts(body, card: card_actions("Evolution Sage", "WAR · 159", stepper: 4), mods: "c-build--one",
      tools: build_tools(pressed: "One card"), summary: build_summary(compact: true))
  end

  def card_face(name) = %(<div class="c-tile__media c-onecard__media"><span class="c-tile__missing">#{name}</span></div>)

  # A card beside the one on screen: seen, and out of reach. At an end its place stays, empty, so the card stays centred.
  def neighbour(name)
    return %(<li class="c-onecard__item c-onecard__item--none" aria-hidden="true" inert></li>) unless name

    %(<li class="c-onecard__item" aria-hidden="true" inert>#{card_face(name)}</li>)
  end

  def card_step(way, label, icon, at_end:)
    css = "c-btn c-btn--secondary c-btn--icon c-onecard__#{way}"
    return %(<button type="button" class="#{css}" aria-label="#{label}" disabled>#{icon}</button>) if at_end

    %(<a class="#{css}" href="#" aria-label="#{label}">#{icon}</a>)
  end

  def copies(lines) = lines.sum { it[:count] }

  def pull_group(title, count, rows) = %(<h2 class="c-pull__place">#{title} <span>#{count}</span></h2><ul class="c-pull__rows">#{rows.join}</ul>)

  def pull_what(name, facts, has = "")
    %(<div class="c-pull__what"><span class="c-pull__name">#{name}</span><span class="c-pull__meta">#{facts.join(" · ")}</span>#{has}</div>)
  end

  def pull_row(line)
    button = %(<button type="button" class="c-btn c-btn--secondary">In the deck#{of_card(line[:name], line[:set])}</button>)
    %(<li class="c-pull__row">#{pull_what(line[:name], [ line[:set], line[:finish], "×#{line[:count]}" ])}#{button}</li>)
  end

  def get_row(line)
    %(<li class="c-pull__row">#{pull_what(line[:name], [ line[:set], "×#{line[:count]}" ], %(<p class="c-pull__has">#{line[:has]}</p>))}</li>)
  end

  def result_group(title, results)
    return "" if results.empty?

    %(<h3 class="c-addcards__group">#{title} <span>#{results.size}</span></h3><ul class="c-addcards__results">#{results.join}</ul>)
  end

  def result_menu(name, set)
    items = [ "Add a proxy", "Add a new copy" ].map { %(<button type="button" class="c-menu__item">#{it}</button>) }
    <<~HTML.strip
      <details class="c-menu" data-controller="menu"><summary class="c-btn c-btn--secondary" aria-label="More for #{name}, #{set}"><span class="c-result__dots" aria-hidden="true">…</span><span class="c-result__more" aria-hidden="true">More</span></summary>
        <div class="c-menu__list">#{items.join}</div></details>
    HTML
  end

  def find_form(css, label) = %(<form class="#{css}"><label class="c-input"><input type="search" aria-label="#{label}" placeholder="#{label}"></label></form>)

  # A small "Change", its name saying what it changes: two stand on one screen.
  def change_button(what) = %(<button type="button" class="c-btn c-btn--ghost c-btn--sm">Change<span class="c-sr">: #{what}</span></button>)

  # The words after a button's visible ones, so two printings of one card differ.
  def of_card(name, set) = %(<span class="c-sr">: #{name}, #{set}</span>)

  def cut_button(name, set) = %(<button type="button" class="c-btn c-btn--secondary">Cut#{of_card(name, set)}</button>)

  # A row's move button holds its short and long labels; the layout shows one.
  def move_button(name, set, zone)
    %(<button type="button" class="c-btn c-btn--secondary c-buildrow__move"><span class="c-buildrow__long">Move to</span>) +
      %(<span class="c-buildrow__short">To</span> #{zone}#{of_card(name, set)}</button>)
  end

  def step_button(glyph, label, disabled: false)
    %(<button type="button" class="c-btn c-btn--secondary c-btn--icon"#{" disabled" if disabled}>) +
      %(<span aria-hidden="true">#{glyph}</span><span class="c-sr">#{label}</span></button>)
  end

  def appbar_brand
    logos = %w[mark mark-reversed].zip(%w[light dark]).map do |file, theme|
      %(<img class="c-logo--#{theme}" src="#{ActionController::Base.helpers.asset_path("wyrms_hoard/wyrms-hoard-#{file}.svg")}" alt="">)
    end.join
    <<~HTML
      <a class="c-appbar__brand" href="#" aria-label="Wyrm's Hoard home">
        <span class="c-appbar__wordmark">#{logos}<span class="c-appbar__name">Wyrm's Hoard</span></span><span class="c-appbar__mark">#{logos}</span>
      </a>
    HTML
  end

  def build_head(deck, place)
    <<~HTML
      <div class="c-build__head">
        <h1 class="c-build__title">#{deck}</h1>
        <p class="c-build__sub">Building · Commander<span class="c-cuts c-build__headcuts"> · cuts go to <b>#{place || "no location"}</b> #{change_button("where cuts go")}</span></p>
      </div>
    HTML
  end

  def zone_tab(zone, current:)
    %(<a href="#"#{%( aria-current="true") if current}><span>#{zone[:name]}</span> <span class="c-zonetabs__count">#{zone[:tab_count]}</span></a>)
  end

  # What a curve's text alternative says of each mana value, the small curve's and the panel's alike.
  def curve_reading
    values = CURVE.each_with_index.map do |(owned, not_held), value|
      split = " (#{owned} owned, #{not_held} not held)" if not_held.positive?
      "#{value == 6 ? "6+" : value}, #{owned + not_held} cards#{split}"
    end
    "mana value #{values.join("; ")}"
  end

  def curve_chart(label)
    max = CURVE.map(&:sum).max
    columns = CURVE.map do |owned, not_held|
      parts = [ ([ "proxy", not_held ] if not_held.positive?), ([ "owned", owned ] if owned.positive?) ].compact
      bar = parts.map { |part, count| %(<div class="c-curve__#{part}" style="--#{part}:#{count};--max:#{max}"></div>) }.join
      %(<div class="c-curve__col"><span class="c-curve__count">#{owned + not_held}</span><div class="c-curve__bar">#{bar}</div></div>)
    end.join
    values = [ 0, 1, 2, 3, 4, 5, "6+" ].map { "<span>#{it}</span>" }.join
    %(<div role="img" aria-label="#{label}"><div class="c-curve__cols" aria-hidden="true">#{columns}</div><div class="c-curve__labels" aria-hidden="true">#{values}</div></div>)
  end

  def cuts_line(place)
    %(<div class="c-buildbar__cuts"><p class="c-cuts">Cuts go to <b>#{place || "no location"}</b></p>) +
      %(#{change_button("where cuts go")}<a class="c-btn c-btn--secondary" href="#">Add cards</a></div>)
  end

  def luminance(rgb)
    red, green, blue = rgb.scan(/[\d.]+/).first(3).map do |value|
      channel = value.to_f / 255
      channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055)**2.4
    end
    0.2126 * red + 0.7152 * green + 0.0722 * blue
  end
end

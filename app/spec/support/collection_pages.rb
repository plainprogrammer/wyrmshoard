# Every page of a collection over data of every kind, and every route that writes one, for the crawls that judge them all:
# the drawn-for forms (spec 123 AC-5.2) and the household's words (spec 127 FR-2). A request spec includes it by name, not
# through `config.include`: other specs define `printing` and `number_line` of their own.
#
# The data says none of "you", "your", "yours" or "my", card text included, so the words' sweep judges the app's own.
module CollectionPagesHelpers
  # The routes that write, of the controllers that act on a collection.
  #
  # @return [Array<String>] each as "controller#action"
  def write_routes
    Rails.application.routes.routes.reject { it.verb == "GET" }.filter_map do |route|
      controller, action = route.defaults.values_at(:controller, :action)
      next if controller.nil? || controller.start_with?("active_storage/", "rails/", "turbo/", "action_mailbox/")

      "#{controller}##{action}" if "#{controller}_controller".camelize.constantize.acts_on_collection?
    end.uniq
  end

  # The pages that move something across to the member's other collection (spec 139). They are 404 unless households
  # show, so {#pages} holds them only then.
  #
  # @param records [Hash] what {#fill} returned
  # @return [Array<String>]
  def crossing_pages(records) = [ new_lot_crossing_path(records[:lot]), new_deck_crossing_path(records[:deck]), new_collection_crossing_path ]

  # The routes of {#write_routes} whose controller moves something across.
  #
  # @return [Array<String>] each as "controller#action"
  def crossing_write_routes
    write_routes.select { "#{it.split("#").first}_controller".camelize.constantize.include?(CrossesCollections) }
  end

  # The pages of a loan (spec 142), whatever kind of collection +records+ are of, so that the sweep of the app's pages
  # opens each route: a household's and a borrower's. {#pages} holds only those of the records' kind.
  #
  # @param records [Hash] what {#fill} returned
  # @return [Array<String>]
  def loan_pages(records) = household_loan_pages(records) + own_loan_pages(records)

  # The household collection's pages of a loan: "Mark returned".
  #
  # @param records [Hash] what {#fill} returned
  # @return [Array<String>]
  def household_loan_pages(records) = [ new_lot_marked_return_path(records[:lent] || records[:lot]) ]

  # A borrower's pages, in their own collection and only while households show: a household copy for a proxy, and the return
  # of the copies borrowed for a deck's zone.
  #
  # @param records [Hash] what {#fill} returned
  # @return [Array<String>]
  def own_loan_pages(records)
    [ new_deck_proxy_borrowing_path(records[:deck], records[:proxy]),
      new_deck_zone_return_path(records[:deck], "main", entry: records[:card].external_key) ]
  end

  # The routes that write a loan, by the kind of collection whose forms post to them.
  #
  # @return [Hash{String => Array<String>}]
  def loan_write_routes = { "shared" => %w[lots/returns#create], "personal" => %w[decks/proxies/borrowings#create decks/returns#create] }

  # The routes of {#loan_write_routes} that no form of the collection of +records+ posts to: the other kind's, and every one
  # while households don't show.
  #
  # @param records [Hash] what {#fill} returned
  # @return [Array<String>]
  def other_loan_write_routes(records)
    ours = crossings_show?(records) ? loan_write_routes.fetch(records[:account].kind) : []
    loan_write_routes.values.flatten - ours
  end

  # Whether households show for the member of +records+' collection, asked at each call: a write can change it.
  #
  # @param records [Hash] what {#fill} returned
  # @return [Boolean]
  def crossings_show?(records) = records[:account].shared? || records[:account].user.household_collection_shows?

  # A printing of its own card, as an import file can name it.
  #
  # @param name [String]
  # @param set [Catalog::Set]
  # @param number [String] the collector number
  # @return [Catalog::Entry]
  def printing(name, set: create(:catalog_set), number: "1") = import_printing(name:, set:, number:)

  # One of everything a collection holds, so that each of its pages has its forms. A household collection gets a loan with
  # no borrower, as a departure leaves one; an own collection that households show for gets a free household copy of its
  # card and a loan of another, linked to its deck's Main zone.
  #
  # @param account [Account] the collection to fill
  # @return [Hash] the records made, by role
  def fill(account)
    set = create(:catalog_set)
    card = printing("Crawl Card #{account.id}", set:, number: "1")
    twins = [ printing("Twin A #{account.id}", set:, number: "7"), printing("Twin B #{account.id}", set:, number: "7") ]
    place = create(:location, account:, name: "Binder")
    empty_place = create(:location, account:, name: "Empty shelf")
    lot = create(:lot, account:, entry: card, location: place, quantity: 3, finish: "nonfoil")
    create(:lot, account:, entry: card, finish: "foil")
    deck = create(:deck, account:)
    create(:lot, account:, entry: printing("Zoned Card #{account.id}"), location: deck.zone("main"))
    empty_deck = create(:deck, account:, name: "Empty deck")
    proxy = create(:deck_proxy, account:, zone: deck.zone("main"), entry: card)
    # A limit over the market price, so that its row says both "You'd pay" and "At or under your price".
    wish = create(:wish, account:, entry: card, quantity: 3, max_price_cents: 300)
    seed_market_price(card, 100)
    finish_price_run(on: Date.new(2026, 11, 12)) unless PriceRefreshRun.exists? # once: a second call of this has its run
    any_wish = create(:wish, account:, identity: printing("Wanted #{account.id}").identity)
    records = { account:, set:, card:, twins:, place:, empty_place:, lot:, deck:, empty_deck:, proxy:, wish:, any_wish: }
    records.merge(fill_loans(records))
  end

  # The loan data of {#fill}.
  #
  # @param records [Hash] the records {#fill} made
  # @return [Hash] `loan` and `lent`, its lot, when a loan was made; else nothing
  # @api private
  def fill_loans(records)
    account, card, deck = records.values_at(:account, :card, :deck)
    if account.shared?
      loan = create(:loan, :unlinked, account:, location: account.locations.create!(kind: "loan", loan_name: "Ada"))
    elsif (household = account.user.household_collection)
      loan = create(:loan, member: account.user, zone: deck.zone("main"))
      create(:lot, account: household, entry: card, finish: "nonfoil", quantity: 2)
    end
    return {} unless loan

    { loan:, lent: create(:lot, account: loan.account, entry: card, location: loan.location, finish: "nonfoil") }
  end

  # Returns every copy lent from the collection of +records+, if it lends: its import preview is refused while anything is
  # borrowed, and would draw no apply form (spec 142 decision 13).
  #
  # @param records [Hash] what {#fill} returned
  # @return [void]
  def remove_loans(records)
    return unless records[:account].shared?

    records[:account].loans.includes(:location).each do |loan|
      records[:account].lots.where(location_id: loan.location_id).destroy_all
      loan.location.destroy!
    end
  end

  # Sends one line of number entry for the collection of +records+.
  #
  # @param records [Hash] what {#fill} returned
  # @param number [String] the collector number
  # @param extra [Hash] more parameters, such as `to:`
  # @return [void]
  def number_line(records, number:, **extra)
    post collection_number_entry_lines_path, params: { type: "mtg", set: records[:set].code, language: "en", kind: records[:account].kind,
      line: { number:, quantity: "1", line_key: SecureRandom.hex(16) } }.merge(extra)
  end

  # What a session holds in the collection, made as the pages make it: a number-entry list, a scanner sitting and a bulk
  # selection.
  #
  # @param user [User] signed in, and working in the collection of +records+
  # @param records [Hash] what {#fill} returned
  # @return [void]
  def work_in(user, records)
    kind = records[:account].kind
    number_line(records, number: "1")
    post scanner_sitting_entries_path, params: { kind:, entry: { printing: records[:card].external_key, finish: "nonfoil",
      reading_key: SecureRandom.hex(16) } }, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    select_everything(user, records[:account])
  end

  # Starts the session's bulk selection with every lot of +account+ selected.
  #
  # @param user [User] signed in
  # @param account [Account]
  # @return [void]
  def select_everything(user, account)
    BulkSelection.for(Session.find_by!(user:), account).restart!(query: "", sort: CollectionTable::Sort.parse(nil, nil), all: true)
  end

  # The path of every page of a collection, over the data of +records+; {#crossing_pages} among them only while households
  # show.
  #
  # @param records [Hash] what {#fill} returned
  # @return [Array<String>]
  def pages(records)
    card, deck, proxy, set = records.values_at(:card, :deck, :proxy, :set)
    every_page = [
      collection_path, collection_path(view: "table"), collection_path(view: "grid"), collection_path(bulk: 1),
      catalog_entries_path, catalog_entries_path(q: "Crawl"), catalog_entry_path(card), catalog_identity_path(card.identity),
      new_catalog_entry_lot_path(card), new_catalog_entry_deck_addition_path(card), new_catalog_entry_wish_addition_path(card),
      new_catalog_identity_wish_addition_path(card.identity),
      edit_lot_path(records[:lot]), new_lot_removal_path(records[:lot]), new_lot_move_path(records[:lot]),
      decks_path, new_deck_path, deck_path(deck), deck_check_path(deck), edit_deck_path(deck), edit_deck_format_path(deck),
      deck_build_path(deck), deck_build_cuts_place_path(deck),
      new_deck_removal_path(deck), new_deck_removal_path(records[:empty_deck]),
      new_deck_zone_proxy_path(deck, "main"), new_deck_zone_proxy_path(deck, "main", entry: card.external_key),
      edit_deck_proxy_path(deck, proxy), new_deck_proxy_removal_path(deck, proxy), new_deck_proxy_replacement_path(deck, proxy),
      new_deck_proxy_copy_path(deck, proxy),
      locations_path, edit_location_path(records[:place]), new_location_removal_path(records[:place]),
      new_location_removal_path(records[:empty_place]),
      collection_number_entry_path, collection_number_entry_path(type: "mtg", set: set.code, language: "en"),
      new_collection_import_preview_path, edit_currency_path,
      wishes_path, edit_wish_path(records[:wish]), new_wish_removal_path(records[:wish]), new_wish_acquisition_path(records[:wish]),
      new_wish_acquisition_path(records[:any_wish]),
      new_collection_condition_change_path, new_collection_move_path, new_collection_bulk_removal_path,
      more_path, scanner_path, new_scanner_sitting_ending_path,
      scanner_printings_path(card: card.identity.external_key, key: "f" * 32, kind: records[:account].kind)
    ]
    return every_page unless crossings_show?(records)

    every_page + crossing_pages(records) + (records[:account].shared? ? household_loan_pages(records) : own_loan_pages(records))
  end

  # Pages only a write leads to: a removal's and a Got it's Undo in the status line, build mode's Undo of its last action,
  # a number-entry line with two matches, an import's preview and, while households show, a crossing's line and a deck crossing's refusal. Yields once on each,
  # with its name, the page as `response`.
  #
  # @param user [User] signed in, and working in the collection of +records+
  # @param records [Hash] what {#fill} returned
  # @return [void]
  def pages_after_a_write(user, records)
    kind = records[:account].kind
    number_line(records, number: "7")
    yield "a number-entry line with two matches"
    move_a_build_row(records)
    yield "a build action's Undo"
    select_everything(user, records[:account])
    post collection_bulk_removals_path, params: { kind: }
    follow_redirect!
    yield "a bulk removal's Undo"
    got = create(:wish, account: records[:account], entry: records[:card], finish: "foil", quantity: 2)
    post wish_acquisition_path(got), params: { kind:, lot: { quantity: "1", finish: "foil" },
      shown: Wish::GotIt.shown_for(got) }
    follow_redirect!
    yield "a Got it's Undo"
    remove_loans(records)
    file = import_upload_file(import_file(user, [ import_row(records[:card]) ]))
    post collection_import_preview_path, params: { export_file: file, kind: }
    yield "the import preview"
    return unless crossings_show?(records)

    cross_one_copy(user, records)
    yield "a crossing's line"
    refuse_a_deck_crossing(user, records) { yield "a deck crossing's refusal" }
  end

  # Moves the deck's proxy row to Considering in build mode, and follows to the build page, which then offers the Undo.
  #
  # @param records [Hash] what {#fill} returned, its collection the one being worked in
  # @return [void]
  def move_a_build_row(records)
    account, card, deck, proxy = records.values_at(:account, :card, :deck, :proxy)
    lent = Loan.deck_lots(owner: account.id, zones: [ deck.zone("main").id ]).where(catalog_entry_id: card.id).where.not(loans: { id: nil })
    post deck_build_card_move_path(deck, "main", card.id), params: { kind: account.kind, to: "considering", view: "main",
      shown: { owned: "0", borrowed: lent.sum(:quantity).to_s, proxy: proxy.quantity.to_s } }
    follow_redirect!
  end

  # Sends the move of the empty deck of +records+ to a collection that has its name, so that the answer is the refusal
  # page, and yields on it. Nothing moves, so no later page loses rows. A place it made for the refusal is removed after
  # the yield: a later pass fills that collection with a deck of the name.
  #
  # @param user [User] signed in, working in that collection, and one households show for
  # @param records [Hash] what {#fill} returned
  # @return [void]
  def refuse_a_deck_crossing(user, records)
    other = records[:account].shared? ? user.account : user.household_collection
    name = records[:empty_deck].name
    place = create(:location, account: other, name:) unless other.locations.top_level.exists?(name_key: Location::Name.key(name))
    post deck_crossing_path(records[:empty_deck]), params: { kind: records[:account].kind,
      direction: records[:account].shared? ? "personal" : "shared", household_stamp: Household::Crossing.stamp(user.household_collection) }
    yield
    place&.destroy!
  end

  # Moves one of two copies of a new lot of the collection of +records+ to the other one, and follows to its line.
  #
  # @param user [User] signed in, working in that collection, and one households show for
  # @param records [Hash] what {#fill} returned
  # @return [void]
  def cross_one_copy(user, records)
    lot = create(:lot, account: records[:account], entry: records[:card], finish: "nonfoil", price_paid_cents: 1, quantity: 2)
    post lot_crossing_path(lot), params: { kind: records[:account].kind, direction: records[:account].shared? ? "personal" : "shared",
      household_stamp: Household::Crossing.stamp(user.household_collection), move: { copies: "1", location_id: "" } }
    follow_redirect!
  end
end

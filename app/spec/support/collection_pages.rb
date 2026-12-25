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
  def crossing_pages(records) = [ new_lot_crossing_path(records[:lot]), new_deck_crossing_path(records[:deck]) ]

  # The routes of {#write_routes} whose controller moves something across.
  #
  # @return [Array<String>] each as "controller#action"
  def crossing_write_routes
    write_routes.select { "#{it.split("#").first}_controller".camelize.constantize.include?(CrossesCollections) }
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

  # One of everything a collection holds, so that each of its pages has its forms.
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
    { account:, set:, card:, twins:, place:, empty_place:, lot:, deck:, empty_deck:, proxy:, wish:, any_wish: }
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
    crossings_show?(records) ? every_page + crossing_pages(records) : every_page
  end

  # Pages only a write leads to: a removal's and a Got it's Undo in the status line, a number-entry line with two matches,
  # an import's preview and, while households show, a crossing's line and a deck crossing's refusal. Yields once on each,
  # with its name, the page as `response`.
  #
  # @param user [User] signed in, and working in the collection of +records+
  # @param records [Hash] what {#fill} returned
  # @return [void]
  def pages_after_a_write(user, records)
    kind = records[:account].kind
    number_line(records, number: "7")
    yield "a number-entry line with two matches"
    select_everything(user, records[:account])
    post collection_bulk_removals_path, params: { kind: }
    follow_redirect!
    yield "a bulk removal's Undo"
    got = create(:wish, account: records[:account], entry: records[:card], finish: "foil", quantity: 2)
    post wish_acquisition_path(got), params: { kind:, lot: { quantity: "1", finish: "foil" },
      shown: Wish::GotIt.shown_for(got) }
    follow_redirect!
    yield "a Got it's Undo"
    file = import_upload_file(import_file(user, [ import_row(records[:card]) ]))
    post collection_import_preview_path, params: { export_file: file, kind: }
    yield "the import preview"
    return unless crossings_show?(records)

    cross_one_copy(user, records)
    yield "a crossing's line"
    refuse_a_deck_crossing(user, records) { yield "a deck crossing's refusal" }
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

# Where a collector lands from a page of one collection when that page no longer stands for the collection they work in:
# spec 113 decision 4's table, as spec 123 changes it (decisions 5 and 7). Used by the drawn-for refusal
# (`DrawnForCollection`) and by the switch.
#
# The address is a request's word, so it is never redirected to: it is followed only on this instance, read back into a
# route, and every answer is a path this module builds. A record the address names is read through the account the caller
# gives, the one the page was drawn for, never through the working collection.
#
# @see file:tenancy-and-accounts.md
module CollectionLanding
  extend ActiveSupport::Concern

  # What an address is recognised under, the page's GET first. The others are there because without Turbo a refused write's
  # redraw leaves the browser on the address the write was sent to.
  RECOGNIZED_METHODS = %i[get post patch delete].freeze

  private
    # The path to land on for +address+. It reads at most one record (a lot, or the session's bulk selection) and writes
    # nothing. Needs a signed-in request.
    #
    # @param address [String, nil] the page's own address, a full URL or a path
    # @param account [Account] the collection the page was drawn for, or the one being left
    # @return [String] a path on this instance; the collection for an address that is nil, foreign, unrecognised or no
    #   page of the table's
    def collection_landing(address, account:)
      path, query_string, query = local_address(address)
      route = path && recognized_route(path)
      return collection_path unless route

      case route[:controller]
      when "collections" then collection_path(query.slice("q", "sort", "dir", "view").symbolize_keys)
      when "collections/selections", "collections/condition_changes", "collections/moves", "collections/crossings",
        "collections/bulk_removals"
        bulk_table_landing(account)
      when %r{\Adecks(/|\z)} then decks_path
      when %r{\Alocations(/|\z)} then locations_path
      when %r{\Awishes(/|\z)} then wishlist_landing(path, query)
      when "catalog/entries", "catalog/identities" then [ path, query_string ].compact.join("?") # the same page: the catalog is global
      when "lots", "lots/removals", "lots/moves", "lots/crossings", "lots/returns", "deck_additions", "wish_additions", "catalog/quick_adds"
        card_landing(route, query, account)
      when %r{\Acollections/number_entries(/|\z)} then collection_number_entry_path
      when "currencies" then edit_currency_path
      when "collections/import_previews", "collections/imports" then new_collection_import_preview_path
      when "mores" then more_path
      else collection_path
      end
    end

    # The path, the query string and its text values of an address on this instance; nil for any other. The path starts with
    # one slash: an address of this host with two would be sent back as another host's.
    def local_address(address)
      local = url_from(address) or return
      uri = URI.parse(local)
      values = Rack::Utils.parse_query(uri.query).select { |_key, value| value.is_a?(String) && value.valid_encoding? }
      [ uri.path.sub(%r{\A/+}, "/"), uri.query, values ]
    rescue URI::InvalidURIError, Rack::QueryParser::QueryLimitError
      nil
    end

    # The route of a path, or nil for none, and for one whose keys don't decode as text (they are recognised as bytes).
    def recognized_route(path)
      RECOGNIZED_METHODS.each do |method|
        route = Rails.application.routes.recognize_path(path, method:)
        return (route if route.values.all? { it.to_s.dup.force_encoding(Encoding::UTF_8).valid_encoding? })
      rescue ActionController::RoutingError
        next
      end
      nil
    end

    # The bulk pages' addresses carry no filter or sort: the session's selection in +account+ holds them.
    def bulk_table_landing(account)
      selection = BulkSelection.of(Current.session, account)
      helpers.collection_listing_path(view: "table", query: selection&.query, sort: selection&.sort)
    end

    # The list's name filter and sort: from its own address, else from the list a wish's form says it came from.
    def wishlist_landing(path, query)
      unless path == wishes_path
        came_from, _query_string, values = local_address(query["return_to"])
        query = came_from == wishes_path ? values : {}
      end
      wishes_path(query.slice("q", "sort").symbolize_keys)
    end

    # The page of the card the address names, by its key or through a lot of +account+; the collection for a lot that
    # account doesn't have.
    def card_landing(route, query, account)
      return catalog_identity_path(route[:identity_external_key]) if route[:identity_external_key]

      key = route[:entry_external_key] || lot_entry_key(route[:lot_id] || route[:id], account)
      return collection_path unless key

      catalog_entry_path(key, **(query["from"] == "collection" ? { from: "collection" } : {}))
    end

    def lot_entry_key(id, account)
      account.lots.includes(:entry).find_by(id:)&.entry&.external_key if id.to_s.match?(Location::ID_TEXT)
    end
end

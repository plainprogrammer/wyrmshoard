# Builds the collection page in its views (spec 004 Story 11, spec 006): the grid, the table, or the
# table in bulk mode. The page uses it, and so do refused actions that re-render a collection URL (FR-5).
module CollectionListing
  extend ActiveSupport::Concern
  include PriceViewing

  private
    # Sets what the collection page renders: `@listing`, and, for the table view only, `@prices`, a `Prices::Reader` loaded from
    # every lot of the page with its finish, a lot with no finish included (spec 101 decision 1). The grid shows no price, so it
    # reads none and `@prices` is nil. A refused bulk action that re-renders the table comes through here too.
    def prepare_collection(query:, location:, sort:, page:, view:, bulk:, path: request.fullpath)
      @bulk, @sort, @listing_path = bulk, sort, path
      @view = bulk ? "table" : view
      @listing = if @view == "table"
        CollectionTable.new(account: Current.account, query:, location:, page:, sort:)
      else
        CollectionGrid.new(account: Current.account, query:, location:, page:)
      end
      @prices = read_prices(@listing.lots.map { |lot| [ lot.entry, lot.finish ] }) if @view == "table"
      @selection_state = CollectionTable::SelectionState.new(table: @listing, selection: BulkSelection.of(Current.session, Current.account)) if bulk
    end

    # The page a collection URL names, e.g. the bulk table to re-render with a refusal.
    def prepare_collection_at(path)
      values = Rack::Utils.parse_query(URI.parse(path).query)
      prepare_collection(query: values["q"], location: values["location"], sort: CollectionTable::Sort.parse(values["sort"], values["dir"]), page: values["page"],
        view: values["view"].presence_in(User::COLLECTION_VIEWS) || Current.user.collection_view, bulk: values["bulk"] == "1", path:)
    end

    def render_collection_refusal(message)
      flash.now[:alert] = message
      render "collections/show", status: :unprocessable_content
    end
end

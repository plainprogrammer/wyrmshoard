# Number entry's page as each of its actions shows it (spec 026): the chosen set and language, the line form with a
# fresh line key, and the member's list in the working collection, newest first.
module NumberEntryPage
  extend ActiveSupport::Concern

  private
    # Where this request sends a line (spec 118 decision 2), read from `to` on the page and on a line's submission alike.
    def destination = NumberEntry.destination(params[:to])

    def set_choice
      @choice ||= NumberEntry::SetChoice.new(text: params[:set], type: params[:type], language: params[:language])
    end

    def render_page(status: :ok)
      set_choice
      @destination = destination
      @line ||= NumberEntry::LineForm.new(set: @choice.set, language: @choice.language, finish: params[:finish],
        location: params[:location], account: Current.account, destination: @destination) if @choice.chosen?
      @line_key = NumberEntry.new_line_key
      list = Current.account.number_entry(Current.user)
      @lines = list ? list.kept_lines.to_a : []
      @unloaded_catalogs = Catalog.unloaded_titles
      @catalogs_named = Catalog.sources.many?
      render "collections/number_entries/show", status:
    end

    # The page for the chosen set and language, keeping the finish; the bare page when none is chosen. The destination is kept
    # either way (spec 118 decision 2).
    def page_path(finish: params[:finish], location: params[:location])
      set_choice
      collection_number_entry_path(**(@choice.chosen? ? @choice.to_params : {}), finish: finish.presence, location: location.presence,
        **helpers.number_entry_destination_params(destination))
    end

    # " You now want 3.", how a wish line's answers say what its wish wants after it (spec 118 AC-2.3, AC-3.2); the
    # household's reading of it in the household collection (spec 127).
    def now_wanted(wish) = " #{helpers.now_wants(wish.quantity)}"
end

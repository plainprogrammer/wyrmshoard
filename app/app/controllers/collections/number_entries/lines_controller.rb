# Adds one line of number entry: its copies merge into the collector's lots, or for a wish line into the matching wish
# (spec 118), and the line joins the list (spec 026 Story 2). A rejected line, or one that needs a choice between matches,
# comes back as typed and nothing changes (Story 4).
class Collections::NumberEntries::LinesController < ApplicationController
  include NumberEntryPage

  def create
    set_choice
    return redirect_to(page_path, status: :see_other) unless @choice.chosen?

    @line = line_form
    return render_page(status: :unprocessable_content) if @line.blank_number? || @line.choice? || @line.invalid?

    added = NumberEntry.add!(account: Current.account, user: Current.user, **@line.add_attributes)
    redirect_to page_path(finish: @line.finish, location: @line.location), status: :see_other, notice: added_notice(added.line)
  rescue ActiveRecord::RecordInvalid => error
    # A wish's cap has its own sentence, with what is already wanted (spec 118 AC-2.8).
    flash.now[:alert] = error.record.is_a?(Wish) ? error.record.errors[:quantity].first : Lot::FULL_MESSAGE
    render_page(status: :unprocessable_content)
  rescue Household::EntryLimit::Reached => error
    flash.now[:alert] = helpers.entry_limit_refusal(error)
    render_page(status: :unprocessable_content)
  rescue ActiveRecord::InvalidForeignKey
    # The location went after the line was judged, removed or moved away with its deck (spec 141 AC-4.8). A new form reads
    # the locations again, so its Location field says what it says of one already gone. A line that still passes failed for
    # another reason, which is not answered here.
    @line = line_form
    raise if @line.valid?

    render_page(status: :unprocessable_content)
  end

  private
    def line_form
      NumberEntry::LineForm.new(**line_params, set: @choice.set, language: @choice.language, account: Current.account, destination:)
    end

    # Said from the stored line, so a replayed request answers as the first did. A wish line adds what is now wanted when
    # that is more than the line itself (spec 118 AC-2.3). The household collection is named where the line went there
    # (spec 127 AC-2.1).
    def added_notice(line)
      added = "Added #{line.quantity} × #{helpers.number_entry_copy(line)}"
      return "#{added}#{helpers.number_entry_place(line)} to #{helpers.collection_words}." unless line.to_wishlist?

      wish = Current.account.wishes.find_by(id: line.wish_id)
      "#{added} to #{helpers.wishlist_words}.#{now_wanted(wish) if wish && wish.quantity > line.quantity}"
    end

    def line_params = params.expect(line: %i[number quantity finish line_key pick location]).to_h.symbolize_keys
end

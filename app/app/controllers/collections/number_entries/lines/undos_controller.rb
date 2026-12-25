# Undoes one line of number entry: its copies leave the lot they went into (spec 026 decision 5, Story 3), or for a wish
# line its quantity leaves the wish (spec 118 decision 6). An undone line has left the list; it, another account's or
# another member's line, or one of a list that Done cleared, is not found (AC-3.8, spec 123 AC-3.6).
class Collections::NumberEntries::Lines::UndosController < ApplicationController
  include NumberEntryPage

  GONE = "That line is no longer in your list.".freeze
  CHANGED = "Those copies have changed in your collection, so they can't be undone here.".freeze
  HOUSEHOLD_CHANGED = "Those copies have changed in the household collection, so they can't be undone here.".freeze
  WISH_CHANGED = "That wish has changed, so this can't be undone here.".freeze

  def create
    line = Current.account.number_entry(Current.user)&.lines&.kept&.includes(:entry)&.find_by(id: params[:line_id])
    return refuse(GONE, status: :not_found) unless line

    # A removed lot can't come back through a bulk removal's Undo any more, as with the scanner's Undo (spec 009). A wish
    # line removes no lot, so it leaves that Undo alone (spec 118 AC-3.10).
    BulkRemoval.supersede!(Current.session) if line.undo!
    redirect_to page_path, status: :see_other, notice: undone_notice(line)
  rescue NumberEntry::Line::NotUndoable
    refuse(line.to_wishlist? ? WISH_CHANGED : helpers.by_collection(CHANGED, HOUSEHOLD_CHANGED), status: :unprocessable_content)
  end

  private
    # A wish line says so, and what is still wanted while the wish remains (spec 118 AC-3.1, AC-3.2).
    def undone_notice(line)
      undone = "Undid #{line.quantity} × #{line.entry.name}"
      return "#{undone}#{helpers.in_household_collection}." unless line.to_wishlist?

      wish = Current.account.wishes.find_by(id: line.wish_id)
      "#{undone} from #{helpers.by_collection("your wishlist", "the household wishlist")}.#{now_wanted(wish) if wish}"
    end

    def refuse(message, status:)
      flash.now[:alert] = message
      render_page(status:)
    end
end

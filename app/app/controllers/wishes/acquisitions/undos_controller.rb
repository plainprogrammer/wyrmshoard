# Undo of a Got it, from the status message right after it (spec 117 decision 8; `Wish::Acquisition#undo!` does it). The
# record is found through the signed-in account and session, so another's is a 404. Every other refusal is an alert on the
# page the message was on.
#
# @see file:collection-and-lots.md
class Wishes::Acquisitions::UndosController < ApplicationController
  SPENT = "This can no longer be undone.".freeze
  CHANGED = "Those copies have changed in your collection, so this can't be undone.".freeze
  HOUSEHOLD_CHANGED = "Those copies have changed in the household collection, so this can't be undone.".freeze

  def create
    record = Current.account.wish_acquisitions.where(session: Current.session).find(params[:acquisition_id])
    undone = record.undo!
    # A removed lot can't come back through a bulk removal's Undo any more, as with number entry's Undo (spec 026).
    BulkRemoval.supersede!(Current.session) if undone.lot_removed
    redirect_to return_path, status: :see_other, notice: notice_for(undone)
  rescue Wish::Acquisition::NotUndoable
    refuse(SPENT)
  rescue Wish::Acquisition::CopiesChanged
    refuse(changed_message)
  rescue ActiveRecord::RecordInvalid => error
    # The wish would pass 9,999, in its own sentence; else the lot no longer saves, a catalog refresh having changed its printing.
    refuse(error.record.is_a?(Wish) ? error.record.errors.first.message : changed_message)
  end

  private
    def notice_for(undone)
      entry = undone.entry
      wants = helpers.by_collection("you now want", "the household now wants")
      "Undid #{undone.quantity.to_fs(:delimited)} × #{entry.display_name} (#{helpers.set_number(entry)})" \
        "#{helpers.in_household_collection}, and #{wants} #{undone.wanted.to_fs(:delimited)}."
    end

    def changed_message = helpers.by_collection(CHANGED, HOUSEHOLD_CHANGED)

    def refuse(message) = redirect_to(return_path, status: :see_other, alert: message)

    # The Wishlist page the message was on; anything else lands on the Wishlist.
    def return_path
      uri = URI.parse(url_from(params[:return_to]).to_s)
      uri.path == wishes_path ? [ uri.path, uri.query ].compact.join("?") : wishes_path
    rescue URI::InvalidURIError
      wishes_path
    end
end

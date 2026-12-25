# Undoes one add of the member's open sitting: its copy leaves the lot it went into (spec 009 Story 4). A Turbo Stream
# answer keeps the scanner on the page; another account's or another member's entry, or one of a sitting that has ended,
# is not found (AC-3.8, spec 123 AC-3.6).
class Scanner::Sittings::Entries::UndosController < ApplicationController
  include ScannerSitting

  REFUSED = {
    "undone" => "That card was already undone.",
    "changed" => "That copy has changed in your collection, so it can't be undone here."
  }.freeze
  HOUSEHOLD_REFUSED = REFUSED.merge("changed" => "That copy has changed in the household collection, so it can't be undone here.").freeze

  def create
    entry = member_sitting&.entries&.includes(printing: :set)&.find_by(id: params[:entry_id])
    return head(:not_found) unless entry

    copy = helpers.scanner_copy(entry.printing, entry.finish)
    BulkRemoval.supersede!(Current.session) if entry.undo!
    message = "Removed 1 × #{copy} from #{helpers.by_collection("your collection", "the household collection")}."
    render turbo_stream: [ say_in("scanner_list_status", message), *added_line(message), *sitting_redraw(focus: :heading) ]
  rescue Scanner::SittingEntry::NotUndoable => error
    refusal = (helpers.household_words? ? HOUSEHOLD_REFUSED : REFUSED).fetch(error.message)
    render turbo_stream: [ say_in("scanner_list_status", refusal, alert: true), *added_line(refusal), *sitting_redraw(focus: :heading) ],
      status: :unprocessable_content
  end

  private
    # Said in the list's region and on the after-add line, which loses its Undo; the list isn't redrawn, since that would
    # read the working collection's sitting into a page of the other (spec 123 decision 7).
    def refuse_drawn_for(message)
      render turbo_stream: [ say_in("scanner_list_status", message, alert: true), *added_line(message) ], status: :unprocessable_content
    end
end

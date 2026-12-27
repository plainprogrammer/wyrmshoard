# The signed-in member's open scanner sitting in the working collection, as the scanner shows it (spec 009 Story 3): the
# sitting and its kept entries, newest first, loaded in the controller and handed to the partials; and the streams that
# redraw it after a change, into the regions spec 082 decision 10 names. The account's places and deck zones come along for
# the sitting's place (spec 040 decision 3, spec 065), loaded once per request.
module ScannerSitting
  extend ActiveSupport::Concern

  private
    # The member's own sitting in the working collection, never another's (spec 123 decision 9), read once a request: ask
    # after a write, not before it, so that the answer is what the write left.
    def member_sitting
      return @member_sitting if defined?(@member_sitting)

      @member_sitting = Current.account.scanner_sitting(Current.user)
    end

    # The open sitting for a page render, less one with no entries at all, no place, no condition and no language, which says
    # nothing and is dropped (spec 040 AC-3.2, spec 163 AC-1.5): what a removed location leaves of a sitting opened only by
    # choosing it.
    def current_sitting
      sitting = member_sitting
      sitting unless sitting&.drop_if_pointless! # {#member_sitting} keeps a destroyed record, so the page is given nil
    end

    # The locals of the sitting partials. The sitting's location is handed over from the one read of the account's choices, so
    # naming a zone ("Deck › Zone") costs no further query (spec 065 decision 1); a location that is gone gives nil, which marks
    # the association loaded and reading nil: right, since the foreign key already nulled the column.
    def sitting_locals(sitting = member_sitting)
      sitting.association(:location).target = account_choices.find(sitting.location_id) if sitting&.location_id
      { sitting:, entries: sitting ? sitting.kept_entries.to_a : [], conditions: scanner_conditions, languages: scanner_languages,
        choices: account_choices, added_any: sitting.present? && sitting.entries.exists? }
    end

    # The scale of the collectible the scanner reads (spec 042 decision 5): condition key => [ long label, short label ]. With
    # {#scanner_languages}, the one place the scanner's controllers name that type for the sitting's choices; the model and the
    # views are handed what they need.
    def scanner_conditions = Catalog.collecting_for(MTG::Reading::COLLECTIBLE_TYPE).conditions

    # The languages that collectible's sitting can be set to (spec 163 decisions 4, 5), once a request, so that the catalog's
    # held languages are read once however often they are asked for.
    def scanner_languages = @scanner_languages ||= Scanner::Languages.of(MTG::Reading::COLLECTIBLE_TYPE)

    # What the sitting's Location select offers, read once per request (spec 065 decision 8): the account's places and zones.
    # A sitting's adds go to one of them or to none, never to a deck's own row.
    def account_choices = @account_choices ||= Location::Choices.new(Current.account)

    # The streams that redraw what shows the sitting (spec 082 decisions 7 to 9): the list's entries, the list sheet's title, the
    # top bar's destination and Done, the count. `focus` (:heading after an Undo) is where focus goes once the entries connect
    # (spec 047 decision 2; spec 082 decision 15). Texts go through html_escape: a stream's string is used as HTML.
    def sitting_redraw(focus: nil)
      locals = sitting_locals
      title = helpers.sitting_title(*locals.values_at(:sitting, :entries, :conditions, :languages))
      [ turbo_stream.replace("scanner_sitting", partial: "scanners/sitting", locals: locals.slice(:sitting, :entries, :conditions, :languages, :added_any).merge(focus:)),
        turbo_stream.update("scanner-sitting-heading", ERB::Util.html_escape(title)),
        turbo_stream.replace("scanner_sitting_bar", partial: "scanners/sitting_bar", locals: locals.slice(:sitting, :conditions, :languages)),
        turbo_stream.replace("scanner_count", partial: "scanners/count", locals: { count: locals[:entries].size }) ]
    end

    # The destination sheet's form, redrawn after a "Set" with focus back on "Set" (spec 047 decision 2).
    def picker_redraw(focus: :set)
      sitting = member_sitting
      turbo_stream.replace("scanner_picker", partial: "scanners/picker",
        locals: { condition: sitting&.condition, location_id: sitting&.location_id, language: sitting&.language,
                  conditions: scanner_conditions, languages: scanner_languages, choices: account_choices, focus: })
    end

    # A sentence in one of the page's live regions (spec 082 decision 10's table): never empty, so every redraw is announced
    # (spec 047 FR-1).
    def say_in(region, message, alert: false)
      turbo_stream.update(region, partial: "shared/status_message", locals: { message:, alert: })
    end

    # The after-add line's sentence and its action: Undo for `entry`, or nothing (spec 082 decision 12).
    def added_line(message, entry: nil, focus: nil)
      [ turbo_stream.update("scanner_added_text", ERB::Util.html_escape(message)),
        turbo_stream.replace("scanner_added_action", partial: "scanners/added_action", locals: { entry:, focus: }) ]
    end
end

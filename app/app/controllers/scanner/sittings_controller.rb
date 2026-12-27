# Sets what the scanner sitting's adds get (spec 042 decisions 2, 8, 9; spec 040 Stories 1–4; spec 163 FR-1): a condition
# from the scanner's vocabulary, a place or a zone among the account's, and a language the catalog holds, each kept, set or
# cleared on its own. The answer is a Turbo Stream that redraws the panel, so the camera and the reading on screen stay,
# except that a change of language drops a shown result, whose printings are of the old one (spec 163 decision 8). Every
# value is checked before anything is written; a value that fails changes nothing, and the first message wins in the order
# condition, location, language.
class Scanner::SittingsController < ApplicationController
  include ScannerSitting

  GONE = Location::GONE # the own collection's reading; a refusal takes the working collection's through Location.gone_message
  UNKNOWN_CONDITION = "That isn't a known condition. Choose again.".freeze
  UNKNOWN_LANGUAGE = "That language isn't in this catalog. Choose again.".freeze

  def update
    attributes = params.expect(sitting: %i[condition location_id language]) # none of the keys (or no sitting) raises ParameterMissing: a 400
    # Read before the write, and not through {#member_sitting}, which would hand the redraws the sitting as it was.
    previous = Current.account.scanner_sitting(Current.user)&.language

    choices = {}
    if attributes.key?(:condition)
      value = attributes[:condition].to_s
      return refuse(UNKNOWN_CONDITION) unless value.empty? || scanner_conditions.key?(value)

      choices[:condition] = value.presence
    end
    if attributes.key?(:location_id)
      value = attributes[:location_id].to_s
      # A place or a zone of the account (spec 065 decision 8); a deck's own row is not a place. The guard is ID_TEXT, so "12abc"
      # and "012" are refused, not cast to 12, and a longer id never reaches a SQLite bind.
      location = Current.account.locations.placeable.includes(:parent).find_by(id: value) if value.match?(Location::ID_TEXT)
      return refuse(Location.gone_message(Current.account)) if value.present? && location.nil?

      choices[:location] = location
    end
    if attributes.key?(:language)
      value = attributes[:language].to_s
      return refuse(UNKNOWN_LANGUAGE) unless scanner_languages.allow?(value, current: previous)

      choices[:language] = value.presence
    end

    sitting = Scanner::Sitting.choose!(account: Current.account, user: Current.user, **choices)
    # The selection on screen sends `shown` with the sheet's form, so no script holds that one shows. A sitting "Set" deleted,
    # or none, has no language.
    dropped = params[:shown].present? && sitting&.language != previous
    message = chosen_message(sitting)
    message = "#{message} Scan the card again." if dropped
    render turbo_stream: [ *(drop_result if dropped), say_in("scanner_destination_status", message), picker_redraw, *sitting_redraw ]
  rescue ActiveRecord::InvalidForeignKey
    # The location went after it was found, removed or moved away with its deck (spec 141 AC-4.8): refused as one already
    # gone is, with the picker redrawn without it.
    refuse(Location.gone_message(Current.account))
  end

  private
    # A sheet drawn in the other collection gets the sentence alone (spec 123 decision 7): the redraw below would read the
    # working collection's sitting into a page of the other.
    def refuse_drawn_for(message)
      render turbo_stream: say_in("scanner_destination_status", message, alert: true), status: :unprocessable_content
    end

    # The refused "Set" redraws what an accepted one does (spec 082 decision 10), so the top bar and the sheet show what the
    # sitting holds, not what the collector chose.
    def refuse(message)
      render turbo_stream: [ say_in("scanner_destination_status", message, alert: true), picker_redraw, *sitting_redraw ], status: :unprocessable_content
    end

    # Empties the selection and the pane's sentence, which returns the shell to the camera (spec 163 decision 8). A send
    # failure stays, so that "Send again" reads under the new language.
    def drop_result = [ turbo_stream.update("scanner_result", ""), turbo_stream.update("status", "") ]

    # Says what later adds get (spec 042 decision 3, spec 047 decision 1): the condition, set or not; the language only when
    # one is set (spec 163 decision 6); the location for an account with locations. A sitting "Set" deleted, or none open, says
    # the nothing-set sentence: a deleted sitting held none of the choices, and `choose!` returns nil when there was none to
    # clear.
    def chosen_message(sitting)
      sitting = nil unless sitting&.persisted? # a destroyed sitting still holds what it had in memory
      parts = [ (sitting&.condition && scanner_conditions.dig(sitting.condition, 0)) || "condition not specified" ]
      parts << scanner_languages.name(sitting.language) if sitting&.language
      parts << (sitting&.location ? "in #{sitting.location.label}" : "no location") if account_choices.any?
      "Cards you scan now: #{parts.join(", ")}."
    end
end

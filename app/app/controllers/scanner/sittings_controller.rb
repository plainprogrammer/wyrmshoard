# Sets what the scanner sitting's adds get (spec 042 decisions 2, 8, 9; spec 040 Stories 1–4): a condition from the scanner's
# vocabulary, a place or a zone among the account's, or both, each or none cleared. The answer is a Turbo Stream that redraws
# the panel, so the camera and the reading on screen stay. Both values are checked before anything is written; a value that
# fails changes nothing, and the condition's message wins when both fail.
class Scanner::SittingsController < ApplicationController
  include ScannerSitting

  GONE = Location::GONE # the own collection's reading; a refusal takes the working collection's through Location.gone_message
  UNKNOWN_CONDITION = "That isn't a known condition. Choose again.".freeze

  def update
    attributes = params.expect(sitting: %i[condition location_id]) # a request with neither key (or no sitting) raises ParameterMissing: a 400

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

    message = chosen_message(Scanner::Sitting.choose!(account: Current.account, user: Current.user, **choices))
    render turbo_stream: [ say_in("scanner_destination_status", message), picker_redraw, *sitting_redraw ]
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

    # Says what later adds get (spec 042 decision 3, spec 047 decision 1): both choices for an account with locations, the
    # condition alone otherwise. A sitting "Set" deleted, or none open, says the nothing-set sentence: a deleted sitting held
    # neither choice, and `choose!` returns nil when there was none to clear.
    def chosen_message(sitting)
      sitting = nil unless sitting&.persisted? # a destroyed sitting still holds what it had in memory
      parts = [ (sitting&.condition && scanner_conditions.dig(sitting.condition, 0)) || "condition not specified" ]
      parts << (sitting&.location ? "in #{sitting.location.label}" : "no location") if account_choices.any?
      "Cards you scan now: #{parts.join(", ")}."
    end
end

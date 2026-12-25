# Why a price refresh run failed, in plain words for the price log (spec 132 decision 8). The run stores
# "<error class>: <message>"; this gives the sentence, and the page shows the stored text only as technical detail.
# The errors a catalog refresh shares are worded by `Catalog::FailureReason`, so both pages say the same.
#
# @see file:prices.md
class Prices::FailureReason
  # The refresh's own refusal to remove prices: its message is the reason, so it is shown, not replaced.
  GUARD = "Prices::Refresh::GuardError".freeze
  # Every error class under this is the file's reader giving up partway.
  DAMAGED_PREFIX = "Zlib::".freeze
  DAMAGED = "The file is cut short or damaged, so it couldn't be read to the end.".freeze
  # The rows of spec 132's table that match one class name exactly.
  SENTENCES = {
    "Catalog::Sources::ConfigurationError" => "A setting for the card data source isn't accepted. The technical detail names it.",
    "Prices::Sources::ConfigurationError" => "The price source is set up wrongly in this version of the app.",
    "Prices::Sources::IntegrityError" => "The source's file couldn't be understood."
  }.freeze
  # What `PriceRefreshRun.start!` stores for a run that was left behind.
  INTERRUPTED = "interrupted".freeze
  # Up to the first full stop that a space or the end of the text follows, so a constant or a decimal doesn't cut it.
  FIRST_SENTENCE = /\A.*?\.(?= |\z)/m

  # The plain sentence for a failed run's stored error.
  #
  # @param error [String, nil] the run's `error`
  # @param collectible_type [String] the type of the run's price source, whose catalog source words its own errors
  # @return [String]
  # @raise [ArgumentError] when the error is one the catalog words and no catalog source is registered for the type
  def self.sentence(error, collectible_type)
    text = error.to_s
    return "Interrupted before it finished." if text == INTERRUPTED

    classed = Catalog::FailureReason::ERROR_TEXT.match(text)
    return Catalog::FailureReason::GENERIC unless classed

    name = classed[:error]
    message = classed.post_match
    return first_sentence(message) if name == GUARD
    return DAMAGED if name.start_with?(DAMAGED_PREFIX)

    # The stand-in keeps the class readable as a class when the message is empty: `Catalog::FailureReason` strips the
    # text, and would otherwise take what is left for free text and show the class name.
    SENTENCES.fetch(name) { Catalog::FailureReason.for("#{classed[0]}#{message.presence || '-'}", collectible_type).sentence }
  end

  # @api private
  def self.first_sentence(message)
    message[FIRST_SENTENCE]&.upcase_first || "#{message.upcase_first}."
  end
  private_class_method :first_sentence
end

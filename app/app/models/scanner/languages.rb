# The languages a scanner sitting can be set to, and their words for people (spec 163 decisions 4 to 6): the codes the
# catalog's last applied refresh holds, named by the collectible's vocabulary. It takes both as given, so it names no
# collectible. The held codes are read once, and only when asked.
class Scanner::Languages
  # The languages of one collectible type. Queries nothing until the held codes are asked for.
  #
  # @param collectible_type [String]
  # @return [Scanner::Languages] over that type's vocabulary and last applied refresh
  def self.of(collectible_type)
    new(Catalog.collecting_for(collectible_type).languages) { Catalog::RefreshRun.held_languages(collectible_type) }
  end

  # @param vocabulary [Hash{String => Array(String, String)}] code => [name, markup tag], in listing order
  # @yieldreturn [Array<String>] the codes the catalog holds
  def initialize(vocabulary, &held)
    @vocabulary = vocabulary
    @held = held
  end

  # The codes there are to choose from.
  #
  # @return [Array<String>] the held codes in the vocabulary's order, a code it doesn't name after them
  def offered
    @offered ||= @held.call.sort_by { |code| [ @vocabulary.keys.index(code) || @vocabulary.size, code ] }
  end

  # Whether the sheet shows the field: there is something to choose, or a choice to clear (spec 163 decision 4).
  #
  # @param current [String, nil] the sitting's language
  # @return [Boolean]
  def offer?(current) = current.present? || offered.size > 1

  # Whether "Set" may store a value: empty, a held code, or the sitting's own, dropped or not (spec 163 decision 5).
  #
  # @param value [String]
  # @param current [String, nil] the sitting's language
  # @return [Boolean]
  def allow?(value, current:) = value.blank? || value == current || offered.include?(value)

  # The sheet's choices: "Not set", the offered languages, then the sitting's own when the catalog dropped it, marked as
  # such so that "Set" can send it back (spec 163 decision 5).
  #
  # @param current [String, nil] the sitting's language
  # @return [Array<Array(String, String)>] the select's [label, value] pairs
  def options(current)
    choices = offered.map { |code| [ name(code), code ] }
    choices << [ "#{name(current)} (not in the catalog)", current ] if current.present? && offered.exclude?(current)
    [ [ "Not set", "" ], *choices ]
  end

  # A language's name for people.
  #
  # @param code [String]
  # @return [String] the language's name, or the code in capitals
  def name(code) = @vocabulary.dig(code, 0) || code.upcase

  # A language's tag for a page's `lang` attribute; Phyrexian and a code with no name have none.
  #
  # @param code [String]
  # @return [String, nil] the markup `lang` value, or none
  def tag(code) = @vocabulary.dig(code, 1)
end

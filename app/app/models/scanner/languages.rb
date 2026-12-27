# The languages a scanner sitting can be set to, and their words for people (spec 163 decisions 4 to 6): the codes the
# catalog's last applied refresh holds, named by the collectible's vocabulary. It takes both as given, so it names no
# collectible. The held codes are read once, and only when asked.
class Scanner::Languages
  # @param collectible_type [String]
  # @return [Scanner::Languages] over that type's vocabulary and last applied refresh
  def self.of(collectible_type) = raise(NotImplementedError)

  # @param vocabulary [Hash{String => Array(String, String)}] code => [name, markup tag], in listing order
  # @yieldreturn [Array<String>] the codes the catalog holds
  def initialize(vocabulary, &held)
    raise NotImplementedError
  end

  # @return [Array<String>] the held codes in the vocabulary's order, a code it doesn't name after them
  def offered = raise(NotImplementedError)

  # Whether the sheet shows the field: there is something to choose, or a choice to clear (spec 163 decision 4).
  #
  # @param current [String, nil] the sitting's language
  # @return [Boolean]
  def offer?(current) = raise(NotImplementedError)

  # Whether "Set" may store a value: empty, a held code, or the sitting's own, dropped or not (spec 163 decision 5).
  #
  # @param value [String]
  # @param current [String, nil] the sitting's language
  # @return [Boolean]
  def allow?(value, current:) = raise(NotImplementedError)

  # @param current [String, nil] the sitting's language
  # @return [Array<Array(String, String)>] the select's [label, value] pairs
  def options(current) = raise(NotImplementedError)

  # @param code [String]
  # @return [String] the language's name, or the code in capitals
  def name(code) = raise(NotImplementedError)

  # @param code [String]
  # @return [String, nil] the markup `lang` value, or none
  def tag(code) = raise(NotImplementedError)
end

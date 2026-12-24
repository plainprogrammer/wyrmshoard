# The printings a collector may say they got for a wish for any printing (spec 117 decision 2).
class Wish::PrintingChoices
  PER_PAGE = 12

  # @param wish [Wish]
  # @param set_code [String, nil]
  # @param page [String, nil]
  def initialize(wish:, set_code: nil, page: nil) = raise(NotImplementedError)

  # The choice a request names.
  #
  # @param external_key [String, nil]
  # @return [Catalog::Entry, nil] the printing when it is one of the choices, whatever the set filter
  def find(external_key) = raise(NotImplementedError)
end

# Turns a wish, or part of it, into owned copies in one write (spec 117 decision 7).
class Wish::GotIt
  # Sentence of a wish that differs from the one the form showed (spec 117 decision 6).
  CHANGED = "This wish changed. Check it and try again."

  # The wish as a form sends it back.
  #
  # @return [Hash{String => String}] "quantity", "printing" (external key or ""), "finish" (key or "")
  def self.shown_for(wish) = raise(NotImplementedError)

  # @param session [Session] whose Undo it will be
  # @param wish [Wish] found through the signed-in account
  # @param printing_key [String, nil] the printing named in the address, read for an any-printing wish only
  # @param fields [Hash{Symbol => String}] quantity, finish, condition, price_paid, location_id
  # @param shown [Hash{String => String}] what the form showed; anything else counts as changed
  # @param location [Location, nil] resolved by the caller through the account
  def initialize(session:, wish:, printing_key:, fields:, shown:, location:) = raise(NotImplementedError)

  # Adds the copies and lowers the wish, or says why not.
  #
  # @return [Symbol] :done, :changed, :invalid or :no_printing
  def save = raise(NotImplementedError)
end

# The one way across a member's own collection and their household's (spec 139 FR-1, ADR 0038).
class Household::Crossing
  # A crossing that may not be made: nothing was written.
  Refused = Class.new(StandardError)

  # The opaque text a crossing page's form carries for the household collection it was drawn for.
  #
  # @param household_collection [Account]
  # @return [String]
  def self.stamp(household_collection) = raise(NotImplementedError)

  # Runs one write across the two collections.
  #
  # @param user [User]
  # @param to [String] the destination's kind
  # @param stamp [String, nil]
  # @return [Object] the block's value
  # @raise [Refused]
  def self.write(user:, to:, stamp:) = raise(NotImplementedError)
end

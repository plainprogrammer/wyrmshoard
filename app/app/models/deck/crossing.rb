# Moves a whole deck, its zones, their copies and their proxies, between a member's own collection and their household's
# (spec 141), inside {Household::Crossing.write}. The destination's rows are new and the source's are deleted in the same
# write (spec 141 decision 8), so nothing that held an id of the deck can write across the two afterwards.
# Collectible-agnostic.
#
# @see file:collection-and-lots.md
class Deck::Crossing
  # The destination can't take the deck: its name or its limit. Nothing was written.
  class Blocked < StandardError
    # @return [Symbol] `:name_taken` or `:full`
    attr_reader :reason
    # @return [String] the deck's name, and its location id in the source, for the refusal page
    attr_reader :name, :deck_id

    # @param reason [Symbol]
    # @param name [String]
    # @param deck_id [String]
    def initialize(reason, name, deck_id)
      @reason, @name, @deck_id = reason, name, deck_id
      super("the destination can't take the deck: #{reason}")
    end
  end

  # @return [String, nil] the moved deck's name, nil until {#call!} has succeeded
  attr_reader :name

  # A move not yet made. Reads and writes nothing.
  #
  # @param user [User] the signed-in member
  # @param to [String] the destination's kind, `"personal"` or `"shared"`
  # @param stamp [String, nil] what {Household::Crossing.stamp} gave the page
  # @param deck_id [String, Integer] the deck's location id in the source
  def initialize(user:, to:, stamp:, deck_id:)
    @user, @to, @stamp, @deck_id = user, to, stamp, deck_id.to_s
  end

  # Moves the deck. It reads every row itself inside the write. Call it once; it joins a caller's transaction under
  # {Household::Crossing}'s rule.
  #
  # @return [self]
  # @raise [ActiveRecord::RecordNotFound] when the id is no deck of the source
  # @raise [Deck::Crossing::Blocked] when the destination has the name or is full
  # @raise [Household::Crossing::Refused] when the user may not make this crossing
  def call!
    raise NotImplementedError
  end
end

# Moves some or all of one lot's copies between a member's own collection and their household's (spec 139).
class Lot::Crossing
  include ActiveModel::Model
  include ActiveModel::Attributes

  attribute :copies, :string
  attr_reader :user, :to, :stamp, :lot_id, :count, :remaining, :lot, :place

  # A move not yet made; {#call!} makes it.
  def initialize(user:, to:, stamp:, lot_id:, location_id: nil, copies: nil)
    super(copies:)
    @user, @to, @stamp, @lot_id, @location_id = user, to, stamp, lot_id, location_id
  end

  # The destination's place or zone as the form's select holds it, "" for none.
  #
  # @return [String]
  def location_id = @location_id.to_s

  # Moves the copies.
  #
  # @return [self]
  def call! = raise(NotImplementedError)
end

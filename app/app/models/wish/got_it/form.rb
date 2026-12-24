# The Got it form's fields (spec 117 decisions 4 and 5): Add a copy's, judged against one wish. The quantity runs from 1 to
# the wish's, and a printing that lists a finish needs one, which is fixed when the wish names a finish the printing lists.
#
# Reads the catalog through the printing's collectible's vocabulary and writes nothing.
class Wish::GotIt::Form < Lot::Form
  # @return [Wish] the wish being got
  attr_accessor :wish

  validate :finish_chosen

  # A form whose quantity, unless one is given, is the wish's: what a form starts at before the collector types. A write
  # gives it even when the request sent none (`quantity: nil`), so that send is refused.
  #
  # @param wish [Wish] the wish being got
  # @param entry [Catalog::Entry] the printing the collector got
  # @param fields [Hash{Symbol => String}] quantity, finish, condition, price_paid, location_id
  # @return [Wish::GotIt::Form]
  def self.for(wish:, entry:, **fields) = new(quantity: wish.quantity.to_s, **fields, wish:, entry:)

  # The finish the copies get whatever is sent: the wish's, when the printing lists it.
  #
  # @return [String, nil] nil when the collector picks, or there is no finish to pick
  def fixed_finish
    wish.finish if wish.finish && vocabulary.finishes_for(entry).include?(wish.finish)
  end

  # Whether the collector has to pick a finish: none is fixed and the printing lists some.
  #
  # @return [Boolean]
  def finish_required? = fixed_finish.nil? && vocabulary.finishes_for(entry).any?

  # The Finish field's value.
  #
  # @return [String, nil] {#fixed_finish} when there is one, else what was sent
  def finish = fixed_finish || super

  private
    # Replaces Add a copy's rule: the limit is the wish's quantity.
    def quantity_in_range
      return if parsed_quantity&.between?(1, wish.quantity)

      errors.add(:quantity, "Enter a number from 1 to #{wish.quantity.to_fs(:delimited)}.")
    end

    def finish_chosen
      errors.add(:finish, "Choose a finish.") if finish.blank? && finish_required?
    end
end

# Parses the add and edit forms' text fields into wish attributes, with per-field errors (spec 110 decisions 7 and 8; as
# `Lot::Form` does for a lot). It holds the printing and finish rules, which the model doesn't: they are judged when a wish is
# made and when its printing or finish changes, never on a stored wish kept as it is.
#
# A nil field means "not sent" and takes the wish's stored value, or for a new wish "any printing", any finish, quantity 1,
# no price and no note. A blank field was sent and clears.
#
# Reads the catalog through the card's collectible's vocabulary and writes nothing.
#
# @see file:collection-and-lots.md
class Wish::Form
  include ActiveModel::Model

  NAMED = "this"
  ANY = "any"
  PRICE_MESSAGE = "Price must be a non-negative amount with at most two decimal places."
  PRICE_MAX_MESSAGE = "Price can be at most 99,999,999.99."
  UNKNOWN_FINISH_MESSAGE = "Choose one of the listed finishes."

  # @return [Catalog::Identity] the card
  attr_reader :identity
  # @return [Catalog::Entry, nil] the printing "This printing" names on this form
  attr_reader :named_entry
  # @return [Wish, nil] the wish being edited, nil when adding
  attr_reader :wish
  # @return [String] the finish field's value, "" for any finish
  attr_reader :finish
  # @return [String] the quantity field's value
  attr_reader :quantity
  # @return [String] the price field's value; a stored price reads "4.00"
  attr_reader :price
  # @return [String] the note field's value
  attr_reader :note

  validate :quantity_in_range, :price_well_formed, :note_short_enough, :finish_offered

  # @param identity [Catalog::Identity] the card
  # @param named_entry [Catalog::Entry, nil] the printing "this" stands for; the caller has checked it is the card's
  # @param wish [Wish, nil] the wish being edited
  # @param printing [String, nil] "this" for +named_entry+, anything else for any printing
  # @param finish [String, nil]
  # @param quantity [String, nil]
  # @param price [String, nil]
  # @param note [String, nil]
  def initialize(identity:, named_entry: nil, wish: nil, printing: nil, finish: nil, quantity: nil, price: nil, note: nil)
    @identity = identity
    @named_entry = named_entry
    @wish = wish
    # An edit that sends no printing field keeps the stored one, which need not be the named one.
    @entry = printing.nil? ? wish&.entry : (named_entry if printing == NAMED)
    @finish = (finish || wish&.finish).to_s
    @quantity = (quantity || wish&.quantity || 1).to_s
    @price = (price || self.class.price_text(wish&.max_price_cents)).to_s
    @note = (note || wish&.note).to_s
  end

  # A stored price as the price field reads it: the one home of that formatting.
  #
  # @param cents [Integer, nil]
  # @return [String, nil] "4.00" for 400, nil for nil
  def self.price_text(cents) = cents && format("%.2f", cents / 100r)

  # The printing choice the form shows as chosen.
  #
  # @return [String] "this" or "any"
  def printing = @entry ? NAMED : ANY

  # The finishes the Finish field offers, without "Any finish": those the card's searchable printings come in, and the
  # wish's own even when none of them lists it (spec 110 decision 7). One query.
  #
  # @return [Array<Array(String, String)>] key and label pairs, in the collectible's order
  def finish_choices
    order = vocabulary.finish_order
    keys = vocabulary.finishes_across(identity) | [ wish&.finish ].compact
    keys.sort_by { |key| [ order.index(key) || order.size, key ] }.map { |key| [ key, vocabulary.finish_label(key) ] }
  end

  # What the fields say, ready for `Wish.add!` or `Wish#revise!`. Call it after `valid?`.
  #
  # @return [Hash] `entry:`, `finish:`, `quantity:`, `max_price_cents:`, `note:`
  def wish_attributes
    { entry: @entry, finish: finish.presence, quantity: parsed_quantity, max_price_cents: price_cents, note: note.presence }
  end

  # Copies a refused wish's errors (the 9,999 cap on a merge) onto the form's fields.
  #
  # @param refused [Wish]
  # @return [Wish::Form] self
  def absorb(refused)
    refused.errors.each do |error|
      field = error.attribute == :max_price_cents ? :price : error.attribute
      errors.add(field, error.message) if %i[finish quantity price note].include?(field)
    end
    self
  end

  private
    def vocabulary = Catalog.collecting_for(identity.collectible_type)

    # Digits only: `Integer` alone would read "1_000" as 1,000.
    def parsed_quantity = quantity.strip[/\A\d+\z/]&.to_i

    def price_cents = price.present? ? (BigDecimal(price.strip) * 100).to_i : nil

    def quantity_in_range
      errors.add(:quantity, Wish::QUANTITY_MESSAGE) unless parsed_quantity&.between?(1, Wish::MAX_QUANTITY)
    end

    def price_well_formed
      return if price.blank?
      return errors.add(:price, PRICE_MESSAGE) unless price.strip.match?(Lot::Form::PRICE)

      errors.add(:price, PRICE_MAX_MESSAGE) if price_cents > Wish::MAX_PRICE_CENTS
    end

    def note_short_enough
      errors.add(:note, Wish::NOTE_MESSAGE) if note.length > Wish::NOTE_LIMIT
    end

    def finish_offered
      chosen = finish.presence
      return if chosen.nil? || stored_choice?
      return if (@entry ? vocabulary.finishes_for(@entry) : vocabulary.finishes_across(identity)).include?(chosen)

      errors.add(:finish, refusal_of(chosen))
    end

    # The stored printing and finish can always be kept, whatever a refresh did to them (spec 110 decision 8).
    def stored_choice? = wish.present? && @entry == wish.entry && finish.presence == wish.finish

    def refusal_of(chosen)
      return UNKNOWN_FINISH_MESSAGE unless vocabulary.finish_order.include?(chosen)

      label = vocabulary.finish_label(chosen)
      @entry ? "That printing doesn't come in #{label}." : "No printing of this card comes in #{label}."
    end
end

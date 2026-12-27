# The add page's form (spec 068 decision 3): the text of Finish and Quantity as typed, checked, then written through
# `Deck::Proxy.add!`. A sentence lands on the field it belongs to; what was typed stays for the page to show again.
#
# The form also says what its page was drawn with ({#shown_fields}), and the write refuses a send whose row no longer holds
# that count, so that one form sent twice records once (spec 165). The count is the exact row the add writes to, so no other
# finish, printing or zone refuses it, unlike Add to deck's count of the whole card ({Deck::Addition}), whose zone isn't
# chosen until after its page is drawn.
# @see file:collection-and-lots.md
class Deck::Proxy::Addition
  include ActiveModel::Model
  include ActiveModel::Attributes

  QUANTITY_SENTENCE = "Enter a number from 1 to 9,999.".freeze
  # The key of the one count a printing that lists no finish shows: an empty key would read as a list in a request, so this
  # stands in, and no vocabulary names a finish so (spec 165 decision 1).
  NO_FINISH = "no_finish".freeze

  attribute :finish, :string
  attribute :quantity, :string, default: "1"
  attr_accessor :account, :zone, :entry
  # @return [#[], nil] the counts the page sent back, by finish key; nil, or a key left out, is not checked
  attr_accessor :shown

  # @return [Deck::Proxy, nil] the proxy {#save} wrote or merged into
  attr_reader :proxy

  # What the page says it was drawn with, by finish key: for each finish the printing lists, or {NO_FINISH} for a printing
  # that lists none, how many proxies of this printing in that finish the zone holds, 0 included. Read from the database at
  # each call, in one query, so a page drawn after a refusal never sends back what was sent.
  #
  # @return [Hash{String => Integer}]
  def shown_fields
    counts = rows.group(:finish).sum(:quantity)
    finishes = Catalog.collecting_for(entry.collectible_type).finishes_for(entry)
    return { NO_FINISH => counts.fetch(nil, 0) } if finishes.empty?

    finishes.to_h { |key| [ key, counts.fetch(key, 0) ] }
  end

  # Checks and writes, in one transaction: the zone is found again, the chosen finish's count is judged, then the number,
  # then `Deck::Proxy.add!`. SQLite opens the transaction as immediate, so no other write can come between the count and the
  # add; `add!`'s savepoint inside it is for its own retry. A send out of date gets `Deck::Proxy::AddCopy::CHANGED` alone.
  #
  # @return [Boolean] false, with a sentence on `errors[:quantity]` or `errors[:finish]`, when nothing was written
  # @raise [ActiveRecord::RecordNotFound] for a zone removed, or moved with its deck, since it was looked up
  def save
    errors.clear
    Deck::Proxy.transaction do
      self.zone = account.locations.find_placeable!(zone.id)
      if stale?
        errors.add(:quantity, Deck::Proxy::AddCopy::CHANGED)
      elsif (count = Deck::Proxy.parse_quantity(quantity))
        @proxy = Deck::Proxy.add!(account:, zone:, entry:, finish: finish.presence, quantity: count)
      else
        errors.add(:quantity, QUANTITY_SENTENCE)
      end
    end
    errors.empty?
  rescue ActiveRecord::RecordInvalid => error
    error.record.errors.each { |message| errors.add(message.attribute == :entry || message.attribute == :zone ? :base : message.attribute, message.message) }
    false
  end

  private
    # The zone's proxies of this printing, of every finish.
    def rows = Deck::Proxy.where(account_id: account.id, location_id: zone.id, catalog_entry_id: entry.id)

    # Whether the row the write would add to no longer holds what the page showed. Only the chosen finish's count is judged,
    # as text; a send that shows nothing for it is not checked (spec 165 decisions 2 and 3, as spec 159 decision 3).
    def stale?
      was = shown&.[](finish.presence || NO_FINISH)
      was.present? && was != rows.where(finish: finish.presence).sum(:quantity).to_s
    end
end

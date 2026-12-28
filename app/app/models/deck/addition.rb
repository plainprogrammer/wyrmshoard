# The Add to deck page's form (spec 071): a zone, a count and a choice of what to use, checked and written in one call. "My
# copies" moves the card's free copies into the zone in the order `Lot::FreeCopies` gives; a proxy is recorded through
# `Deck::Proxy.add!`; from an own collection, "Borrow from the household collection" lends the household's free copies for
# the zone inside `Household::Crossing` (spec 142 Story 1). A sentence lands on the field it belongs to; what was typed stays
# for the page to show again.
#
# The form also says what its page showed ({#shown_fields}), and the write refuses a send whose count no longer holds, so that
# one form sent twice adds once (spec 159). The count is the one the write reads; a send that shows nothing is not checked.
#
# The zone must be one of the account's zones of a deck of the printing's collectible type (`Location::Choices#decks_of`): any
# other value is `ActiveRecord::RecordNotFound` (a 404), never an error on the form, so no sentence tells another account's
# zone from a missing one. Collectible-agnostic: finishes and category words come from the printing's vocabulary.
# @see file:collection-and-lots.md
class Deck::Addition
  include ActiveModel::Model
  include ActiveModel::Attributes

  CHOOSE_ZONE = "Choose a deck and zone.".freeze
  CHOOSE_USE = "Choose what to use.".freeze
  USE_SHAPE = /\A(copies|household|proxy|proxy:.+)\z/

  # One radio of "What to use": its value (`copies`, `household`, `proxy:<finish key>` or `proxy`), its kind and the finish
  # key for a proxy.
  Use = Data.define(:value, :kind, :finish)

  # The sentence for a free copy whose stored finish or condition its collectible no longer offers, so that it can't be
  # moved into a deck until it is edited: this form's refusal, and build mode's "One more" (spec 173 AC-3.11, AC-3.12).
  #
  # @param entry [Catalog::Entry] the copy's printing, its set loaded or loadable
  # @return [String]
  def self.unmovable_message(entry) = "Nothing changed. #{printing_words(entry)} can't be moved until it is edited."

  # "Shock (ABC · 7)", as a refusal names a lot's printing.
  #
  # @api private
  def self.printing_words(entry) = "#{entry.name} (#{entry.set.code.upcase} · #{entry.number})"

  # The sentence when there is no copy to use, by whose collection it is (spec 127 decision 6): the model's error here and
  # the Use my copy page's empty state.
  #
  # @param name [String] the card's name
  # @param account [Account, nil] nil reads as an own collection
  # @return [String]
  def self.no_free_copy_message(name, account)
    account&.shared? ? "The household collection has no free copy of #{name} to use." : "You have no free copy of #{name} to use."
  end

  attribute :zone_id, :string
  attribute :quantity, :string, default: "1"
  attribute :use, :string
  attribute :shown_copies, :string
  attribute :shown_household, :string
  attribute :shown_proxies, :string

  attr_reader :account, :entry, :zone, :count, :proxy

  # @param account [Account] the working collection
  # @param entry [Catalog::Entry] the shown printing, `deck_addable?`
  # @param user [User, nil] the signed-in member; without one no household copy is offered or borrowed
  # @param stamp [String, nil] the page's `household_stamp`, which a borrow is judged by (`Household::Crossing.write`)
  def initialize(account:, entry:, user: nil, stamp: nil, **fields)
    super(**fields)
    @account, @entry, @user, @stamp = account, entry, user, stamp
  end

  # The decks the card can be added to, with their zones.
  #
  # @return [Array<Location::Choices::Group>] the account's decks of the printing's type with their zones
  def groups = @groups ||= Location::Choices.new(account).decks_of(entry.collectible_type)

  # Whether the account has a deck to add the card to; with none the page shows a sentence and no form (decision 12).
  #
  # @return [Boolean]
  def decks? = groups.any?

  # The card's free copies as the page shows them; {#save} reads them again under the write lock, so this is never what a take
  # is judged on.
  #
  # @return [Lot::FreeCopies] as of the first call
  def free = @free ||= Lot::FreeCopies.new(account:, entry:)

  # The household's free copies of the card, which a borrow takes from (spec 142 AC-1.1). Read to draw the page; {#save}
  # reads them again inside the crossing.
  #
  # @return [Lot::FreeCopies, nil] as of the first call; nil unless the account is an own collection and the user's household
  #   has a household collection
  def household_free
    return @household_free if defined?(@household_free)

    shared = @user&.household_collection if account.personal?
    @household_free = shared && Lot::FreeCopies.new(account: shared, entry:)
  end

  # What the page says it showed, by the form's field names: the free count of each "What to use" label that has one, and how
  # many proxies of the card the collection has, 0 included, which the page shows nowhere (spec 159 ruling R2). Plain digits,
  # without the labels' delimiter, because {#save} compares them as text (decision 1). One query besides the labels' own reads.
  #
  # @return [Hash{Symbol => Integer}]
  def shown_fields
    { shown_copies: free.total, shown_household: household_free&.total }.select { |_name, count| count&.positive? }
      .merge(shown_proxies: proxies_of_card)
  end

  # The radios of "What to use" in page order: My copies when copies are free, then the household's copies when it has a free
  # one (spec 142 AC-1.1, AC-1.2), then one proxy per finish the printing lists, or one with no finish for a printing that
  # lists none (decision 9).
  #
  # @return [Array<Use>]
  def uses
    @uses ||= begin
      copies = free.total.positive? ? [ Use.new("copies", :copies, nil) ] : []
      copies << Use.new("household", :household, nil) if household_free&.total&.positive?
      finishes = vocabulary.finishes_for(entry)
      proxies = finishes.empty? ? [ Use.new("proxy", :proxy, nil) ] : finishes.map { |finish| Use.new("proxy:#{finish}", :proxy, finish) }
      copies + proxies
    end
  end

  # The radio to check when the page is drawn: what was sent while that is still an option, else the only option when nothing
  # was sent and nothing refused, a page opened fresh (spec 060 decision 14), whether or not {#save} ran. After a refusal
  # nothing is chosen for the collector: the number stays filled in, so a radio they did not pick would be one press from
  # recording proxies (spec 167, #619).
  #
  # @return [String, nil]
  def chosen
    return use if uses.any? { |option| option.value == use }

    uses.first.value if uses.one? && use.nil? && errors.empty?
  end

  # A proxy option's finish in the vocabulary's words ("Foil").
  #
  # @param use [Use]
  # @return [String, nil] nil for a proxy with none
  def finish_label(use) = use.finish && vocabulary.finish_label(use.finish)

  # Checks and writes.
  #
  # @return [Boolean] false, with sentences on `errors`, when nothing was written
  # @raise [ActiveRecord::RecordNotFound] for a zone that is not one of the offered zones, or removed while the request ran
  # @raise [Household::Crossing::Refused] for a borrow the crossing refuses, with nothing written
  def save
    errors.clear
    offered = zone_id.blank? ? nil : offered_zone!
    errors.add(:zone_id, CHOOSE_ZONE) if offered.nil?
    errors.add(:use, CHOOSE_USE) unless USE_SHAPE.match?(use.to_s)
    return false if errors.any?

    case use
    when "copies" then take(offered)
    when "household" then borrow(offered)
    else add_proxy(offered)
    end
  end

  private
    def vocabulary = Catalog.collecting_for(entry.collectible_type)

    # Read each time: {#save} reads it inside its write.
    def proxies_of_card = Deck::Proxy.of_card(account:, entry:).sum(:quantity)

    def offered_zone!
      groups.flat_map(&:zones).find { |candidate| candidate.id.to_s == zone_id.to_s } || raise(ActiveRecord::RecordNotFound, "no such zone")
    end

    # One write transaction that finds the zone, reads the free copies, chooses the picks and moves them, so the count is judged
    # on what is free at the write (AC-3.8). `Refused` leaves the block before it is mapped to a sentence: `Lot::Move` joins this
    # transaction, so a rescue inside it would commit the earlier moves.
    def take(offered)
      fresh = nil
      Lot.transaction do
        @zone = account.locations.find_placeable!(offered.id)
        fresh = Lot::FreeCopies.new(account:, entry:)
        wanted = judge_count(fresh, account, shown_copies)
        @count = Lot::MoveIntoZone.new(account:, zone: @zone, picks: fresh.take(wanted)).call! if wanted
      end
      errors.empty?
    rescue Lot::MoveIntoZone::Refused => error
      refuse(error, fresh)
    end

    # The same take from the household's free copies, lent for the zone instead of moved (spec 142 AC-1.3): the crossing reads
    # the membership and both collections, so the zone is found again through the own one and the copies are read through the
    # household one. `Refused` leaves the crossing before it is mapped, as in {#take}.
    def borrow(offered)
      fresh = nil
      Household::Crossing.write(user: @user, to: "shared", stamp: @stamp) do |own, household|
        @zone = own.locations.find_placeable!(offered.id)
        fresh = Lot::FreeCopies.new(account: household, entry:)
        wanted = judge_count(fresh, household, shown_household)
        @count = Loan::Borrowing.new(household:, borrower: @user, zone: @zone, picks: fresh.take(wanted)).call! if wanted
      end
      errors.empty?
    rescue Lot::MoveIntoZone::Refused => error
      # The cap is on what the household lends of one identity, so it names no lot (spec 142 AC-1.6, decision 16).
      return refuse(error, fresh) unless error.reasons.value?(:cap)

      refuse_text(:base, Lot::FULL_MESSAGE)
    end

    # The typed count against what is free at the write; nil, with the sentence on its field, when it can't be taken. In this
    # order: nothing free at all, then a page out of date (spec 159 decisions 2 and 4), then the number.
    def judge_count(fresh, from, shown)
      total = fresh.total
      return refuse_count(:use, self.class.no_free_copy_message(entry.name, from)) if total.zero?
      return refuse_count(:quantity, Deck::Proxy::UseCopies::CHANGED) if stale?(shown, total)

      wanted = Integer(quantity.to_s.strip, 10, exception: false)
      return wanted if wanted&.between?(1, total)

      refuse_count(:quantity, "Enter a number from 1 to #{ActiveSupport::NumberHelper.number_to_delimited(total)}.")
    end

    def refuse_count(attribute, sentence)
      errors.add(attribute, sentence)
      nil
    end

    # Whether the count the page showed is no longer +now+. A send that shows nothing is not checked (spec 159 decision 3).
    def stale?(shown, now) = shown.present? && shown != now.to_s

    # A refusal of the move as a sentence naming the first lot: the cap, or a lot that fails its own validation. The other
    # reasons (`:not_free`, `:count`) can't happen here, the picks having been chosen under the same lock, and read as the
    # second.
    def refuse(error, fresh)
      id, reason = error.reasons.first
      lot = fresh.lots.find { |candidate| candidate.id == id }
      return refuse_text(:base, self.class.unmovable_message(lot.entry)) unless reason == :cap

      most = ActiveSupport::NumberHelper.number_to_delimited(Lot::MAX_QUANTITY)
      refuse_text(:base, "Nothing changed. #{self.class.printing_words(lot.entry)} would have more than #{most} copies in one lot.")
    end

    # The zone is found again inside the write, as in {#take}: one removed, or moved with its deck, since {#save} looked it up
    # is a 404. Written through the earlier record, `Deck::Proxy` would find no deck for it and say the card isn't of the
    # deck's collectible (#590). The card's proxy count, then the number typed, are judged inside it too (spec 159 decision 2).
    def add_proxy(offered)
      finish = use.delete_prefix("proxy").delete_prefix(":").presence
      Deck::Proxy.transaction do
        @zone = account.locations.find_placeable!(offered.id)
        if stale?(shown_proxies, proxies_of_card)
          errors.add(:quantity, Deck::Proxy::AddCopy::CHANGED)
        elsif (@count = Deck::Proxy.parse_quantity(quantity))
          @proxy = Deck::Proxy.add!(account:, zone: @zone, entry:, finish:, quantity: @count)
        else
          errors.add(:quantity, Deck::Proxy::Addition::QUANTITY_SENTENCE)
        end
      end
      errors.empty?
    rescue ActiveRecord::RecordInvalid => error
      error.record.errors.each do |message|
        attribute = { quantity: :quantity, finish: :use }.fetch(message.attribute, :base)
        errors.add(attribute, message.message)
      end
      false
    end

    def refuse_text(attribute, sentence)
      errors.add(attribute, sentence)
      false
    end
end

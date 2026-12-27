# A card's printings in one language, English unless another is asked for, in the order the scanner's selection row shows
# them (`Scanner::Selection`, spec 088; spec 009 Story 2's "Other printings"; spec 163 decision 3), retired ones left out.
# With a confident artwork (spec 011 AC-7.5), the printings sharing it come first; then those matching what was read (set
# and number, then set, then number); each group in the catalog's newest-first order.
class Scanner::OtherPrintings
  # How many printings the selection loads at once, and per "Show 20 more" (`Scanner::Selection::STEP` reads it).
  SHOWN = 20

  def self.plain_number(number) = number.to_s.sub(/\A0+(?=\d)/, "").downcase.presence

  def initialize(identity:, set_code: nil, number: nil, artwork: nil, language: "en")
    @identity = identity
    @language = language
    @set_code = set_code.to_s.downcase.presence
    @number = self.class.plain_number(number)
    @artwork = artwork
  end

  # The printings in the object's language, in the order above, their sets and extensions loaded and `identity` set to
  # the one the object was given, so that naming a printing's card costs no query. Read once per object.
  #
  # @return [Array<Catalog::Entry>]
  def entries
    @entries ||= newest_first.each_with_index.sort_by { |entry, index| [ group(entry), index ] }.map(&:first)
  end

  # The printing the scanner offers in place of a read one, in the object's language (spec 163 decision 3): the read
  # printing itself when it is already in the language and not retired, searchable or not, because a token or an art card
  # can be read by its collector line and must not be said to have no printing in its own language (spec 163 Terms); else
  # the newest of `entries` with its set and number, else the first of `entries`, else, with none in the language, the read
  # printing itself. No query beyond the one read of `entries`.
  #
  # @param entry [Catalog::Entry] a printing of the card
  # @return [Array(Catalog::Entry, Symbol)] the printing and :twin, :first (not the read one's twin) or :none
  def offer(entry)
    if entry.language == @language && !entry.retired?
      [ entry, :twin ]
    elsif (twin = newest_first.find { it.catalog_set_id == entry.catalog_set_id && it.number == entry.number })
      [ twin, :twin ]
    elsif entries.any?
      [ entries.first, :first ]
    else
      [ entry, :none ]
    end
  end

  private
    def newest_first
      @newest_first ||= Catalog::Entry.searchable.where(catalog_identity_id: @identity.id, language: @language).newest_first.includes(:set).to_a.tap do |all|
        Catalog::Entry.preload_extensions(all)
        all.each { it.association(:identity).target = @identity }
      end
    end

    def group(entry)
      return 0 if @artwork && entry.extension&.illustration_id == @artwork

      set = @set_code && entry.set.code.casecmp?(@set_code)
      number = @number && self.class.plain_number(entry.number) == @number
      if set && number then 1
      elsif set then 2
      elsif number then 3
      else 4
      end
    end
end

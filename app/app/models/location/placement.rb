# How a lot's place is written for people and in an export file, and how it is keyed and resolved (spec 062 D6, D2, D4). One
# home so the label, the file's key and the resolution of a place never disagree. Collectible-agnostic: a zone is a
# location's child, and no game is named here.
#
# A file writes a lot's place as `null`, a place's name, `{ "deck" => name, "zone" => key }` or, for a lot a household lent
# (spec 142), `{ "borrowed_by" => name, "from" => place name or null }`. Its identity's place value is `nil`, a place's
# comparison key, the pair `[deck key, zone key]` or a {Borrowed}. A String, an Array and a {Borrowed} never compare equal,
# so a place called "Box" and the zone "main" of a deck called "Box" are different places (AC-6.12), and a loan is neither.
# @see file:data-portability.md
module Location::Placement
  # A borrowed lot's place as its identity holds it: the comparison keys of the borrower's name and of the source place's,
  # +from+ nil when it has no source. Its own class, so that nothing that reads an Array as a deck's zone reads it as one.
  Borrowed = Data.define(:by, :from)

  # The label of a zone wherever a lot's place is shown: "Izzet Tempo › Main".
  #
  # @param name [String] the zone's name
  # @param deck_name [String] the name of the deck the zone belongs to
  # @return [String]
  def self.label(name, deck_name) = "#{deck_name}#{Location::ZONE_SEPARATOR}#{name}"

  # A lot's place as an export file writes it.
  #
  # @param kind [String, nil] the location's kind, nil for an unplaced lot
  # @param name [String, nil] the location's name (a place's name, or a loan's borrower's)
  # @param zone [String, nil] the zone's key, for a zone
  # @param deck_name [String, nil] the zone's deck's name, for a zone
  # @param from [String, nil] a loan's source place's name, nil for none
  # @return [nil, String, Hash{String => String, nil}]
  # @raise [ArgumentError] for a kind a lot can't be in (a deck's own row)
  def self.written(kind:, name:, zone:, deck_name:, from: nil)
    case kind
    when nil then nil
    when "place" then name
    when "deck_zone" then { "deck" => deck_name, "zone" => zone }
    when "loan" then { "borrowed_by" => name.delete("\0"), "from" => from } # a user's name may hold U+0000, which the format refuses
    else raise ArgumentError, "a lot can't be in a location of kind #{kind.inspect}"
    end
  end

  # A lot's place as its identity holds it.
  #
  # @param name_key [String, nil] the place's comparison key; a loan's is its own and is not read
  # @param zone [String, nil] the zone's key
  # @param deck_key [String, nil] the zone's deck's comparison key
  # @param borrowed_by [String, nil] a loan's borrower's name, as stored
  # @param from_key [String, nil] a loan's source place's comparison key, nil for none
  # @return [nil, String, Array<String>, Borrowed] nil, the place's key, `[deck key, zone key]` or a loan's value
  # @raise [ArgumentError] for a kind a lot can't be in
  def self.key(kind:, name_key:, zone:, deck_key:, borrowed_by: nil, from_key: nil)
    case kind
    when nil then nil
    when "place" then name_key
    when "deck_zone" then [ deck_key, zone ]
    when "loan" then Borrowed.new(by: comparison_key(borrowed_by), from: from_key)
    else raise ArgumentError, "a lot can't be in a location of kind #{kind.inspect}"
    end
  end

  # What a file's `location` value keys to, normalised as a collector's typed name is (`Location::Name`): the deck's name,
  # the borrower's and the source's become comparison keys and the zone key is kept as written.
  #
  # @param value [nil, String, Hash] the file's value, as parsed
  # @return [nil, String, Array<String>, Borrowed] the same shape {.key} answers
  # @raise [ArgumentError] when the value is none of the shapes (a reader has judged it first)
  def self.file_key(value)
    case value
    when nil then nil
    when String then comparison_key(value)
    when Hash
      return [ comparison_key(value["deck"]), value["zone"] ] unless borrowed?(value)

      Borrowed.new(by: comparison_key(value["borrowed_by"]), from: value["from"] && comparison_key(value["from"]))
    else raise ArgumentError, "a place is null, a name, a deck and zone or a borrower and source, not #{value.class}"
    end
  end

  # Whether a file's `location` value is a borrowed lot's: an object naming a borrower. It says nothing of whether the
  # value is well-formed.
  #
  # @param value [Object] the file's value, as parsed
  # @return [Boolean]
  def self.borrowed?(value) = value.is_a?(Hash) && value.key?("borrowed_by")

  def self.comparison_key(name) = Location::Name.key(Location::Name.normalise(name))
  private_class_method :comparison_key

  # The location id a key stands for.
  #
  # @param key [nil, String, Array<String>] from {.key} or {.file_key}; never a {Borrowed}, whose loan the import makes itself
  # @param places [Hash{String => Integer}] place ids by comparison key
  # @param zones [Hash{Array<String> => Integer}] zone ids by `[deck key, zone key]`
  # @return [Integer, nil] nil for nil
  # @raise [KeyError] when the key is in neither hash
  def self.resolve(key, places:, zones:) = key.is_a?(Array) ? zones.fetch(key) : (places.fetch(key) if key)
end

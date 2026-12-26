# A user's name and a household's name (spec 148): what is taken off them as they are assigned and what they are refused
# for, written once, so that the two are judged alike. A name is judged when its record is new or its value changes, so a
# name stored before the rule is read, shown, copied and saved around as it is.
#
# A model that includes it has a `name` column and says its own sentences in `NAME_ERRORS`: for each answer of {.fault},
# what `errors.add(:name, …)` takes.
# @see file:tenancy-and-accounts.md
module DisplayName
  extend ActiveSupport::Concern

  # The longest name, in code points: a user's since spec 004 AC-4.3, and a household's (spec 143). The households'
  # `households_name_length` check says it too, and `Location::LOAN_NAME_LIMIT`, a borrower's copied name, must hold it.
  MAX_LENGTH = 100
  # What is taken off both ends: white space of any script; U+0000, which is not white space but which `String#strip` took
  # off before this rule, and at which SQLite's `length()`, asked by the households' check constraint, stops; and the
  # zero-width space, word joiner and U+FEFF that a paste leaves behind (ruled by the maintainer, 2026-12-26). No joiner,
  # variation selector or tag character: at the end of a name they belong to an emoji or a letter.
  ENDS = /\A[\p{White_Space}\u0000\u200B\u2060\uFEFF]+|[\p{White_Space}\u0000\u200B\u2060\uFEFF]+\z/
  # What leaves no mark, so that a name made of nothing else is blank. U+2800, the blank Braille pattern, is in none of the
  # Unicode classes, and is named for that.
  UNSEEN = /\A[\p{White_Space}\p{Cc}\p{Cf}\p{Default_Ignorable_Code_Point}\u2800]*\z/
  # Cc alone: the format characters (Cf) join emoji and shape Persian and Indic words, so a name keeps them.
  CONTROL = /\p{Cc}/
  # The embeddings, overrides and isolates: each can reverse the order of the words a page shows after the name. Not the
  # marks U+200E, U+200F and U+061C, which reorder nothing beyond their neighbours (ruled by the maintainer, 2026-12-26).
  DIRECTION = /[\u202A-\u202E\u2066-\u2069]/

  included do
    normalizes :name, with: ->(name) { DisplayName.normalise(name) }

    # On every record not yet saved, so that one given no name at all is refused and not left to the database.
    validate :name_is_acceptable, if: -> { new_record? || will_save_change_to_name? }
  end

  # The name as it is stored: what was typed, without what is taken off its ends.
  #
  # @param text [String]
  # @return [String]
  def self.normalise(text) = text.gsub(ENDS, "")

  # Why a name is refused. One answer, the first that applies.
  #
  # @param name [String, nil] as {.normalise} leaves it
  # @return [Symbol, nil] `:blank` (nothing in it can be seen), `:control`, `:direction` (a hidden control that reorders
  #   text), `:too_long`, or nil when it is accepted
  def self.fault(name)
    name = name.to_s
    if name.match?(UNSEEN) then :blank
    elsif name.match?(CONTROL) then :control
    elsif name.match?(DIRECTION) then :direction
    elsif name.length > MAX_LENGTH then :too_long
    end
  end

  # A stored name without the characters a name can't be written with, for a name made from another one (a household of
  # one's), where a refusal would stop something a person asked for.
  #
  # @param name [String, nil]
  # @return [String]
  def self.writable(name) = name.to_s.gsub(Regexp.union(CONTROL, DIRECTION), "")

  private
    def name_is_acceptable
      fault = DisplayName.fault(name)
      errors.add(:name, self.class::NAME_ERRORS.fetch(fault), count: MAX_LENGTH) if fault
    end
end

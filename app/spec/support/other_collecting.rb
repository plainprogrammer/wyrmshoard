# A second collecting vocabulary, registered for one example with :other_collecting as the type "other" (spec 042 AC-4.5). Its
# scale has one condition, "mint", which the scanner's own vocabulary doesn't know. It also registers one deck format whose key,
# "standard", another collectible registers as well, so a spec can show that a format key is unique within its type only
# (spec 062 AC-1.2).
module OtherCollecting
  CONDITIONS = { "mint" => [ "Mint", "M" ] }.freeze

  # The heading the New deck page groups this type's formats under when formats of two types are offered.
  def self.category_name = "Other cards"
  def self.conditions = CONDITIONS
  def self.special_finishes = []
  def self.finishes_for(_entry) = []
  def self.finish_label(finish) = finish.to_s.humanize

  # No finishes in any order: this vocabulary's collectible has none.
  def self.finish_order = []

  # It names no language (spec 163).
  def self.languages = {}

  # No card of this vocabulary's collectible comes in a finish.
  def self.finishes_across(_identity) = []

  # Nor does any of many printings.
  def self.finishes_by_entry(_entry_ids) = {}

  # Nor does the catalog list one for it.
  def self.known_finishes = []

  # Nor, then, does any printing come in one (spec 117 decision 2).
  def self.searchable_entries_with(_identity, _finish) = Catalog::Entry.none

  # Built on first use, not at load: this file loads before the examples, and the seam's constants are the application's.
  def self.formats
    @formats ||= [
      Catalog::Formats::Format.new(
        key: "standard", name: "Standard", default: true,
        zones: [ Catalog::Formats::Zone.new(key: "deck", name: "Deck"), Catalog::Formats::Zone.new(key: Catalog::Formats::CONSIDERING, name: "Considering") ]
      )
    ].freeze
  end
end

RSpec.configure do |config|
  config.around(:each, :other_collecting) do |example|
    Catalog.collecting["other"] = "OtherCollecting"
    example.run
  ensure
    Catalog.collecting.delete("other")
  end
end

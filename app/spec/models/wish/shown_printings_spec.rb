require "rails_helper"

RSpec.describe Wish::ShownPrintings, type: :model do
  def card(name) = create(:catalog_identity, name:)

  def printing(identity, released_on, language: "en", set: create(:catalog_set, released_on:), **attributes)
    create(:catalog_entry, identity:, language:, set:, released_on:, **attributes)
  end

  def shown(*identities) = described_class.for(identities.map(&:id))

  def year(number) = Date.new(number, 1, 1)

  # A card whose newest printings are each one the rule passes over, and the printing it should pick.
  def english_card
    identity = card("English")
    printing(identity, year(2001))
    newest = printing(identity, year(2002))
    printing(identity, year(2003), language: "ja")
    printing(identity, year(2004), retired_at: 1.day.ago)
    printing(identity, year(2005), kind: "token")
    [ identity, newest ]
  end

  def foreign_card
    identity = card("Foreign")
    printing(identity, year(2001), language: "ja")
    newest = printing(identity, year(2002), language: "de")
    printing(identity, year(2003), retired_at: 1.day.ago)
    [ identity, newest ]
  end

  def gone_card
    identity = card("Gone")
    printing(identity, year(2001), retired_at: 1.day.ago)
    [ identity, printing(identity, year(2002), kind: "token") ]
  end

  it "shows the newest English searchable printing, then the newest searchable, then any, then none", :aggregate_failures do # AC-3.7
    expected = [ english_card, foreign_card, gone_card ]
    none = card("None")

    found = shown(*expected.map(&:first), none)

    expect(found.transform_values(&:id)).to eq(expected.to_h { |identity, entry| [ identity.id, entry.id ] })
    expect(found).not_to have_key(none.id)
  end

  it "breaks a tie of one day as the catalog's newest-first order does: set code, number by value, language", :aggregate_failures do
    day = Date.new(2010, 1, 1)
    by_set = card("By set")
    early_code = create(:catalog_set, code: "aaa", released_on: day)
    late_code = create(:catalog_set, code: "bbb", released_on: day)
    printing(by_set, day, set: late_code, number: "1")
    first_set = printing(by_set, day, set: early_code, number: "1")

    by_number = card("By number")
    printing(by_number, day, set: early_code, number: "10")
    second = printing(by_number, day, set: early_code, number: "2")

    by_language = card("By language")
    printing(by_language, day, set: early_code, number: "3", language: "ja")
    german = printing(by_language, day, set: early_code, number: "3", language: "de")

    found = shown(by_set, by_number, by_language)

    expect(found.values_at(by_set.id, by_number.id, by_language.id)).to eq([ first_set, second, german ])
  end

  it "loads each printing's set in two statements for any number of cards", :aggregate_failures do
    cards = Array.new(5) { |n| card("Card #{n}").tap { printing(it, Date.new(2001, 1, 1)) } }
    found = nil

    expect(count_queries { found = shown(*cards) }).to eq(2)
    expect(found.values.map { it.association(:set).loaded? }).to eq([ true ] * 5)
    expect(count_queries { described_class.for([]) }).to eq(0)
  end
end

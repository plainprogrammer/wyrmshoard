# What a wish's row says the account owns of it: an exact match (spec 110 decision 6). A wish for any printing counts the
# account's copies of the card, a printing wish its copies of that printing, whatever card the wish still names; a wish that
# names a finish counts only the copies recorded with it, so a copy with no finish counts towards "any finish" alone. Copies
# in decks count. A proxy is not a lot, so it never does.
#
# The rule lives here and in this class's spec alone, so it can change here alone (spec 110 Open Question 4).
#
# @see file:collection-and-lots.md
module Wish::OwnedCounts
  # The copies the account owns towards each wish.
  #
  # @param account [Account]
  # @param wishes [Array<Wish>] of that account
  # @return [Hash{Integer => Integer}] copies by wish id, 0 for none. One statement whatever the number of wishes, and none
  #   for no wish.
  def self.for(account, wishes)
    return {} if wishes.empty?

    any, named = wishes.partition { it.catalog_entry_id.nil? }
    lots = account.lots.joins(:entry)
    owned = lots.where(catalog_entries: { catalog_identity_id: any.map(&:catalog_identity_id) })
      .or(lots.where(catalog_entry_id: named.map(&:catalog_entry_id)))
      .group("catalog_entries.catalog_identity_id", :catalog_entry_id, :finish).sum(:quantity)
    by_card = owned.group_by { |(card, _, _), _| card }
    by_entry = owned.group_by { |(_, entry, _), _| entry }

    wishes.to_h do |wish|
      found = (wish.catalog_entry_id ? by_entry[wish.catalog_entry_id] : by_card[wish.catalog_identity_id]).to_a
      found = found.select { |(_, _, finish), _| finish == wish.finish } if wish.finish
      [ wish.id, found.sum { |_, quantity| quantity } ]
    end
  end
end

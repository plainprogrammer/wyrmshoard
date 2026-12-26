# What a page that moves or returns copies says when what it showed no longer holds, so that one form sent twice acts once
# (spec 154). Its four pages take their sentences here. They are the ones Edit copy and Use my copy say (the maintainer's
# ruling of 2026-12-26), and another wording for these four is a change here alone. The judgement itself is the lot's
# ({Lot#shows_other_quantity?}, {Lot#shows_other_place?}), made inside each write on the lot as the write reads it.
# Collectible-agnostic.
# @see file:collection-and-lots.md
module Lot::StaleSend
  CHANGED = Lot::CHANGED
  MOVED = Lot::MOVED
  # For a page that lists several lots.
  SEVERAL_CHANGED = Deck::Proxy::UseCopies::CHANGED

  # The one sentence for a page of one lot, the quantity's before the place's.
  #
  # @param lot [Lot] as the write read it
  # @param quantity [String, Integer, nil] the quantity the page showed; blank is not checked
  # @param location [String, Integer, nil] the id of the place the page showed, `""` for none; nil is not checked
  # @return [String, nil] nil while what was shown still holds
  def self.sentence(lot, quantity:, location: nil)
    return CHANGED if lot.shows_other_quantity?(quantity)

    MOVED if lot.shows_other_place?(location)
  end
end

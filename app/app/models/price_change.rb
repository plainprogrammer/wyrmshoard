# One row of price history, in the prices database: the price of a printing in a series from a source on the day it
# differed from the last one recorded; a row with no cents records that the price went away that day (spec 081; spec
# 089). WITHOUT ROWID, keyed by printing, source, series and day, with no other index. Written by the daily refresh with
# `upsert_all` on that key, so a second write for the same day replaces the first (validations are skipped on purpose,
# as for `CurrentPrice`).
#
# A row is dated the file of the run that wrote it, which isn't always the day the price moved: a run that catches
# history up writes the price it finds. And rows exist only for the printings the history level covered, so a gap
# between two rows doesn't say the price held (spec 119 decision 5).
#
# @see file:prices.md
class PriceChange < PricesRecord
  self.primary_key = %i[catalog_entry_id price_source_id price_series_id recorded_on]
end

require "rails_helper"

# What a refresh writes to history for wished printings (spec 125), over the widget sources. Which printings a wish
# covers is in `tracked_printings_spec.rb`; the levels' own rules are in `refresh_levels_spec.rb`.
RSpec.describe Prices::Refresh, type: :model do
  def refresh = described_class.new("fake_source", job_id: "job-1")
  def day = PriceRefreshHelpers::DAY
  def foil = Prices::Sources::Series.new(finish: "foil", currency: "USD", kind: "market")
  def both_series = [ PriceRefreshHelpers::PLAIN, foil ]
  def history_of(entry) = PriceChange.where(catalog_entry_id: entry.id).order(:recorded_on).pluck(:recorded_on, :cents)
  # A widget printing of a card of its own, so that a wish for its card covers it alone.
  def widget(key) = widget_entry(key, identity: create(:catalog_identity, collectible_type: "widgets"))
  def seeded(key, cents = 100) = widget(key).tap { seed_price(it, cents) }
  # The file of `days` after the first, with a version of its own.
  def use_file(records, days, **) = use_widget_sources(records:, version: "v#{days}", reported_on: day + days, **)
  def quotes(key, plain, foiled) = [ widget_quote(key, plain), widget_quote(key, foiled, series: foil) ]

  describe "at tracked", price_history: :tracked do
    it "writes history for an unowned printing a wish names, and for no other (spec 125 AC-1.1)", :aggregate_failures do
      wished = widget("wished")
      other = widget("other")
      create(:wish, entry: wished)
      use_file(quotes("wished", 1, 2) + quotes("other", 3, 4), 0, series: both_series)

      run = refresh.call

      expect(history_of(wished)).to contain_exactly([ day, 1 ], [ day, 2 ])
      expect(history_of(other)).to be_empty
      expect(run).to have_attributes(history_rows: 2, tracked_printings: 1)
    end

    it "counts and writes once a printing that is owned and wished for both ways (spec 125 AC-1.7)", :aggregate_failures do
      printing = widget("w-1")
      create(:lot, entry: printing)
      create(:wish, entry: printing)
      create(:wish, identity: printing.identity)
      use_file([ widget_quote("w-1", 100) ], 0)

      run = refresh.call

      expect(history_of(printing)).to eq([ [ day, 100 ] ])
      expect(run).to have_attributes(history_rows: 1, tracked_printings: 1)
    end

    it "starts a wished printing's history at the next refresh, not when it is wished (spec 125 AC-1.8)", :aggregate_failures do
      printing = widget("w-1")
      use_file(quotes("w-1", 100, 200), 0, series: both_series)
      refresh.call

      create(:wish, identity: printing.identity)

      expect(history_of(printing)).to be_empty

      use_file(quotes("w-1", 100, 200), 1, series: both_series)
      refresh.call

      expect(history_of(printing)).to contain_exactly([ day + 1, 100 ], [ day + 1, 200 ])
    end

    it "stops writing when the wish is removed, and deletes nothing (spec 125 AC-2.1)", :aggregate_failures do
      printing = seeded("w-1")
      wish = create(:wish, entry: printing)
      use_file([ widget_quote("w-1", 150) ], 0)
      refresh.call
      wish.destroy!
      use_file([ widget_quote("w-1", 175) ], 1)

      run = refresh.call

      expect(history_of(printing)).to eq([ [ day - 1, 100 ], [ day, 150 ] ])
      expect(run).to have_attributes(repriced: 1, history_rows: 0, tracked_printings: 0)
    end
  end

  %w[off full].each do |level|
    it "reads no wish at #{level} (spec 125 AC-2.2)", :aggregate_failures, price_history: level.to_sym do
      create(:wish, entry: widget("w-1"))
      create(:wish, identity: widget("w-2").identity)
      use_file([ widget_quote("w-1", 1), widget_quote("w-2", 2) ], 0)
      recorder = StatementRecorder.new

      run = ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { refresh.call }

      expect(run.status).to eq("finished")
      expect(recorder.statements.map(&:sql).grep(/\bwishes\b/)).to be_empty
    end
  end
end

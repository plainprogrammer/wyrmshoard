require "rails_helper"

# Spec 132: what only a browser shows of the price refresh log, /admin/price_refreshes: it fits a phone, a run's details
# open without scripting, and the summary that opens them meets the touch floor.
RSpec.describe "Admin price refresh log in a browser", type: :system do
  let(:source) { PriceSource.sync!(MTG::Scryfall::PriceQuotes) }
  let(:long_file) { "default-cards-#{'9' * 120}" }

  def run_on_day(days_ago, **attributes)
    started = days_ago.days.ago
    PriceRefreshRun.create!(price_source: source, status: "finished", started_at: started, finished_at: started, **attributes)
  end

  # Every column a row reads, with a long unbroken error and file name.
  def every_figure
    { run_on: Date.current, source_version: long_file, languages: "en,ja", download_seconds: 12.5, processing_seconds: 1234.5,
      file_bytes: 432_013_312, database_bytes: 432_013_312, lines_read: 108_412, quotes_seen: 99_244, printings_matched: 100_000,
      unknown_printings: 1500, malformed: 2000, removal_candidates: 1012, history_level: "tracked", history_rows: 1204,
      tracked_printings: 3500, current_price_rows: 200_000, price_change_rows: 1_000_000, free_pages: 256, page_size: 4096,
      wal_bytes: 4_194_304, start_memory_bytes: 104_857_600, peak_memory_bytes: 209_715_200, repriced: 1204, added: 30, removed: 12,
      unchanged: 98_000, removals_withheld: 3 }
  end

  it "never scrolls sideways at 360px and 375px, with a run's details closed and open (AC-4.3)", :aggregate_failures do
    run_on_day(4) # nothing measured, and two days before the next: a missed-days line
    run_on_day(1, status: "failed", error: "Catalog::Sources::TransientError: GET https://example.test/#{'x' * 160}", **every_figure)
    system_sign_in_as(create(:admin))

    [ 360, 375 ].each do |width|
      expect(open_in_narrow_frame(admin_price_refreshes_path, width:, ready: "main")).to eq([ width, true ]), "scrolls sideways at #{width}px"
      within_narrow_frame do
        expect(page).to have_css(".c-runlog__gap")
        all(".c-runlog__details > summary").each(&:click)
        expect(page).to have_css(".c-runlog__details[open] dd", text: long_file)
      end
      expect(narrow_frame_fits?).to be(true), "scrolls sideways at #{width}px with the details open"
    end
  end

  it "gives the details summary and the link to the failed jobs 44px on a coarse pointer", :aggregate_failures do
    run_on_day(1, status: "failed", error: "interrupted")
    system_sign_in_as(create(:admin))
    visit admin_price_refreshes_path
    height = ->(selector) { find(selector).evaluate_script("this.getBoundingClientRect().height") }
    targets = [ ".c-runlog__details > summary", ".c-runlog__run p > a" ]

    targets.each { |target| expect(height.call(target)).to be < 44 }
    inject_coarse(needs: targets)
    targets.each { |target| expect(height.call(target)).to be >= 44, "#{target} is under 44px" }
  end

  context "with scripting off" do
    before { driven_by :rack_test } # an instance method: before the sign-in, or it goes through Firefox

    it "opens a run's details (AC-1.6)", :aggregate_failures do
      run_on_day(1, source_version: "default-cards-20261218")
      system_sign_in_as(create(:admin))
      visit admin_price_refreshes_path

      expect(page).to have_no_css("dd", text: "default-cards-20261218")
      find("summary", text: "Run details").click
      expect(page).to have_css("dd", text: "default-cards-20261218")
    end
  end
end

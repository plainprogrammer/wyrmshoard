require "rails_helper"

# Spec 132: the admin's price refresh log, /admin/price_refreshes.
RSpec.describe "Admin price refresh log", type: :request do
  let(:admin) { create(:admin) }
  let(:source) { PriceSource.sync!(MTG::Scryfall::PriceQuotes) }

  def page = Nokogiri::HTML5(response.body)

  # The node's text as a reader meets it: every piece of text, in order, a space apart.
  def text(node) = node.xpath(".//text()").map(&:text).join(" ").squish

  def rows = page.css("ol.c-runlog__list > li.c-runlog__run")

  # Each line of the list in order: a missed-days sentence, or a run's start.
  def lines
    page.css("ol.c-runlog__list > li").map { |line| text(line["class"] == "c-runlog__gap" ? line : line.at_css("time")) }
  end

  def december(day, hour = 3, minute = 15) = Time.utc(2026, 12, day, hour, minute)

  def run_at(time, on: source, status: "finished", **attributes)
    PriceRefreshRun.create!(price_source: on, status:, started_at: time, finished_at: (time unless status == "running"), **attributes)
  end

  # Signs in and reads the page as at `now`, both inside the travel, so the session is never older than the page.
  def read_at(now, **params)
    travel_to(now) do
      sign_in_as(admin)
      get admin_price_refreshes_path(params)
    end
  end

  describe "who reads it (AC-1.2)" do
    it "is for admins only", :aggregate_failures, :public_catalog do
      admin # an instance with no user yet sends everyone to first run instead
      member = create(:user)

      get admin_price_refreshes_path
      expect(response).to redirect_to(new_session_path)

      sign_in_as(member)
      get admin_price_refreshes_path
      expect(response).to have_http_status(:not_found)

      delete session_path
      sign_in_as(admin)
      get admin_price_refreshes_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe "the list" do
    it "lists each run with its start and status, newest first (AC-1.3)", :aggregate_failures do
      runs = %w[finished failed skipped running].each_with_index.map { |status, index| run_at(december(20 + index), status:) }

      read_at(december(23, 12))

      expect(lines).to eq([ "23 Dec 2026 03:15 UTC", "22 Dec 2026 03:15 UTC", "21 Dec 2026 03:15 UTC", "20 Dec 2026 03:15 UTC" ])
      expect(rows.map { text(it.at_css(".c-runlog__head .c-runlog__status")) }).to eq(%w[Running Skipped Failed Finished])
      expect(rows.map { it["id"] }).to eq(runs.reverse.map { "price_refresh_run_#{it.id}" })
      expect(rows.first.at_css(".c-runlog__head time")["datetime"]).to eq("2026-12-23T03:15:00Z")
    end

    it "states missed days between runs and above the newest (AC-3.1, AC-3.3)", :aggregate_failures do
      [ december(17), december(19), december(22) ].each { run_at(it) }

      read_at(december(25, 12))

      expect(lines).to eq([
        "No run for 2 days, 23 Dec 2026 to 24 Dec 2026.", "22 Dec 2026 03:15 UTC",
        "No run for 2 days, 20 Dec 2026 to 21 Dec 2026.", "19 Dec 2026 03:15 UTC",
        "No run on 18 Dec 2026.", "17 Dec 2026 03:15 UTC"
      ])
    end

    it "pages 30 runs (AC-4.1)", :aggregate_failures do
      runs = Array.new(31) { run_at(Time.utc(2026, 11, 10, 10) + it.days) }
      now = runs.last.started_at + 1.hour

      read_at(now)
      expect(rows.size).to eq(30)
      expect(text(page.at_css(".c-pager__position"))).to eq("Page 1 of 2")
      expect(page.at_css(".c-pager a[rel=next]")["href"]).to eq(admin_price_refreshes_path(page: 2))

      read_at(now, page: 2)
      expect(rows.map { it["id"] }).to eq([ "price_refresh_run_#{runs.first.id}" ])

      read_at(now, page: "9")
      expect(text(page.at_css(".c-pager__position"))).to eq("Page 2 of 2")

      read_at(now, page: "abc")
      expect(text(page.at_css(".c-pager__position"))).to eq("Page 1 of 2")
    end

    it "says there is no run yet (AC-1.7)", :aggregate_failures do
      sign_in_as(admin)

      get admin_price_refreshes_path

      expect(text(page.at_css("main .c-empty"))).to eq("No price refresh has run yet. Prices appear after the first daily refresh.")
      expect(page.at_css("main ol")).to be_nil
      expect(page.at_css("main .c-pager")).to be_nil
    end

    it "names the source, counts its runs and links to Jobs (AC-1.8, AC-2.6)", :aggregate_failures do
      other = PriceSource.create!(key: "gone", name: "Gone", attribution: "As reported.", hosted_paid_allowed: false)
      run_at(december(21))
      run_at(december(22), on: other)

      read_at(december(22, 12))
      expect(text(page.at_css(".c-pagehead__title"))).to eq("Price refreshes")
      expect(text(page.at_css(".c-pagehead__stats"))).to eq("#{source.name} · 1 run")
      expect(rows.size).to eq(1)

      run_at(december(22))
      read_at(december(22, 12))
      expect(text(page.at_css(".c-pagehead__stats"))).to eq("#{source.name} · 2 runs")
      expect(response.body).not_to include("Gone")
      expect(page.css("main a").select { text(it) == "Jobs" }.map { it["href"] }).to eq([ admin_jobs_path, admin_jobs_path ])
      expect(page.at_css("main a.c-admin__add")["href"]).to eq(admin_jobs_path)
    end
  end

  describe "what a run says" do
    let(:now) { december(23, 12) }

    def row_of(run) = page.at_css("#price_refresh_run_#{run.id}")

    def part(run, name) = row_of(run).at_css("p.c-runlog__#{name}")&.then { text(it) }

    def figures(run) = row_of(run).css("details.c-runlog__details > dl.c-details > div").map { [ text(it.at_css("dt")), text(it.at_css("dd")) ] }

    # What the row says before anything is opened: its text without the disclosure.
    def line_of(run) = row_of(run).dup.tap { it.css("details").remove }.then { text(it) }

    it "shows what a finished run changed (AC-1.4)", :aggregate_failures do
      counts = { repriced: 1204, added: 30, removed: 12, unchanged: 98_000 }
      held_back = run_at(december(22), removals_withheld: 3, **counts)
      clean = run_at(december(23), **counts)

      read_at(now)

      expect(part(held_back, "counts")).to eq("1,204 changed · 30 newly priced · 12 removed · 98,000 unchanged · 3 removals withheld")
      expect(part(clean, "counts")).to eq("1,204 changed · 30 newly priced · 12 removed · 98,000 unchanged")
      expect(part(clean, "reason")).to be_nil
      expect(row_of(clean).css("a")).to be_empty
    end

    it "words one withheld removal in the singular (AC-1.4)" do
      held_back = run_at(december(22), removals_withheld: 1)

      read_at(now)

      expect(part(held_back, "counts")).to eq("0 changed · 0 newly priced · 0 removed · 0 unchanged · 1 removal withheld")
    end

    it 'shows the database size, "Not measured", or nothing while running (AC-1.5)', :aggregate_failures do
      measured = run_at(december(19), database_bytes: 432_013_312)
      closed = %w[finished skipped failed].map { run_at(december(20), status: it) }
      running = run_at(december(23, 11, 59), status: "running", database_bytes: nil)

      read_at(now)

      expect(part(measured, "size")).to eq("Prices database 412 MB")
      expect(closed.map { part(it, "size") }).to eq([ "Prices database Not measured" ] * 3)
      expect(part(running, "size")).to be_nil
    end

    # A value for every column "Run details" reads.
    def every_figure
      { finished_at: december(18, 3, 20), run_on: Date.new(2026, 12, 18), source_version: "default-cards-20261218", languages: "en,ja",
        download_seconds: 0.0, processing_seconds: 1234.56, file_bytes: 432_013_312, lines_read: 108_412, quotes_seen: 99_244,
        printings_matched: 100_000, unknown_printings: 1500, malformed: 2000, removal_candidates: 1012, history_level: "tracked",
        history_rows: 1204, tracked_printings: 3500, current_price_rows: 200_000, price_change_rows: 1_000_000, free_pages: 256,
        page_size: 4096, wal_bytes: 4_194_304, start_memory_bytes: 104_857_600, peak_memory_bytes: 209_715_200, error: "RuntimeError: a thing" }
    end

    # The lines "Run details" makes of them, in the order of spec 132's table.
    def every_figure_line
      [
        [ "Closed at", "18 Dec 2026 03:20 UTC" ], [ "File date", "18 Dec 2026" ], [ "File", "default-cards-20261218" ], [ "Languages", "en, ja" ],
        [ "Download time", "0.0 s" ], [ "Processing time", "1,234.6 s" ], [ "File size", "412 MB" ], [ "Lines read", "108,412" ],
        [ "Prices seen", "99,244" ], [ "Printings matched", "100,000" ], [ "Unknown printings skipped", "1,500" ],
        [ "Unreadable records", "2,000" ], [ "Prices checked for removal", "1,012" ], [ "History level", "tracked" ],
        [ "History rows written", "1,204" ], [ "Tracked printings", "3,500" ], [ "Current prices stored", "200,000" ],
        [ "Price changes stored", "1,000,000" ], [ "Free space in the database", "1 MB" ], [ "Write-ahead log", "4 MB" ],
        [ "Memory at start", "100 MB" ], [ "Peak memory", "200 MB" ], [ "Technical detail", "RuntimeError: a thing" ]
      ]
    end

    it "lists each recorded figure in its format, and only those (AC-1.6)", :aggregate_failures do
      full = run_at(december(18), **every_figure)
      bare = run_at(december(17))

      read_at(now)

      expect(text(row_of(full).at_css("details.c-runlog__details > summary"))).to start_with("Run details")
      expect(figures(full)).to eq(every_figure_line)
      expect(figures(bare)).to eq([ [ "Closed at", "17 Dec 2026 03:15 UTC" ], [ "Prices seen", "0" ] ])
      expect(page.css("ol.c-runlog__list .is-data")).to be_empty
    end

    # Each stored error of spec 132's table of failure sentences, with the sentence it reads as.
    def failures
      shared = Catalog::FailureReason::REASONS.fetch("Catalog::Sources::TransientError")
      percent = (Prices::Refresh::MAX_REMOVED_SHARE * 100).to_i
      guard = "Prices::Refresh::GuardError: 12 of 100 current prices are missing from the file, more than the #{percent} percent a day may " \
              "lose, so nothing was removed. A lasting drop is refused until Prices::Refresh::MAX_REMOVED_SHARE is raised."
      {
        guard => "12 of 100 current prices are missing from the file, more than the #{percent} percent a day may lose, so nothing was removed.",
        "Zlib::GzipFile::Error: unexpected end of file" => "The file is cut short or damaged, so it couldn't be read to the end.",
        "Catalog::Sources::ConfigurationError: unknown language" => "A setting for the card data source isn't accepted. The technical detail names it.",
        "Prices::Sources::ConfigurationError: key is missing" => "The price source is set up wrongly in this version of the app.",
        "Prices::Sources::IntegrityError: no date" => "The source's file couldn't be understood.",
        "Catalog::Sources::TransientError: 503" => shared,
        "interrupted" => "Interrupted before it finished.",
        "NoMethodError: undefined method" => "An unexpected error stopped it."
      }
    end

    it "says why a run failed and keeps the class out of the line (AC-2.1, AC-2.2, AC-2.6)", :aggregate_failures do
      errors = failures
      runs = errors.keys.map { run_at(december(22), status: "failed", error: it, repriced: 5) }

      read_at(now)

      expect(runs.map { part(it, "reason") }).to eq(errors.values)
      expect(runs.map { line_of(it) }.grep(/::/)).to be_empty
      expect(runs.map { figures(it).to_h["Technical detail"] }).to eq(errors.keys)
      expect(runs.map { row_of(it).css("a").map { |link| [ text(link), link["href"] ] } })
        .to all(eq([ [ "Failed jobs", admin_jobs_path(status: "failed") ] ]))
      expect(part(runs.first, "counts")).to eq("5 changed · 0 newly priced · 0 removed · 0 unchanged")
      expect(row_of(runs.first).element_children.map { it["class"] || it.at_css("a")&.then { "link" } })
        .to eq(%w[c-runlog__head c-runlog__reason c-runlog__counts link c-runlog__size c-runlog__details])
    end

    it "escapes the stored error", :aggregate_failures do
      failed = run_at(december(21), status: "failed", error: "RuntimeError: <b>x</b>")
      skipped = run_at(december(22), status: "skipped", error: "<b>x</b> already applied")

      read_at(now)

      expect(response.body).to include("RuntimeError: &lt;b&gt;x&lt;/b&gt;", "Skipped: &lt;b&gt;x&lt;/b&gt; already applied")
      expect(row_of(failed).css("b") + row_of(skipped).css("b")).to be_empty
    end

    it "shows each skip reason as stored, with no counts (AC-2.3)", :aggregate_failures do
      reasons = [ "the catalog has no printing of the type widgets yet", "default-cards-20261218 already applied",
                  "a later file (2026-12-20) was already read; this one is dated 2026-12-18", "already running" ]
      runs = reasons.map { run_at(december(22), status: "skipped", error: it, repriced: 4, quotes_seen: 4) }

      read_at(now)

      expect(runs.map { part(it, "reason") }).to eq(reasons.map { "Skipped: #{it}" })
      expect(runs.map { part(it, "counts") }).to all(be_nil)
      expect(runs.flat_map { figures(it).map(&:first) }.uniq).to eq([ "Closed at" ])
      expect(page.css("ol.c-runlog__list a")).to be_empty
    end

    it "says a running run has made no progress once it is left behind, and changes nothing (AC-2.4)", :aggregate_failures do
      behind = run_at(december(23, 10), status: "running", updated_at: now - 22.minutes - 40.seconds, repriced: 7)
      working = run_at(december(23, 11), status: "running", updated_at: now - 5.minutes)

      expect { read_at(now) }.not_to change { PriceRefreshRun.order(:id).map(&:attributes) }

      expect(part(behind, "reason")).to eq("No progress for 22 minutes. The next refresh closes it as interrupted.")
      expect(part(behind, "counts")).to eq("7 changed · 0 newly priced · 0 removed · 0 unchanged")
      expect(part(working, "reason")).to be_nil
      expect(row_of(behind).css("a")).to be_empty
    end

    it "shows no counts for a failed or running run that counted nothing (AC-2.5)", :aggregate_failures do
      empty = %w[failed running].map { run_at(december(23, 11, 59), status: it, quotes_seen: 9) }
      held_back = run_at(december(22), status: "failed", removals_withheld: 3)

      read_at(now)

      expect(empty.map { part(it, "counts") }).to all(be_nil)
      expect(empty.flat_map { figures(it).map(&:first) }).not_to include("Prices seen")
      expect(part(held_back, "counts")).to eq("0 changed · 0 newly priced · 0 removed · 0 unchanged · 3 removals withheld")
    end

    it "renders every status with nothing measured", :aggregate_failures do
      finished = run_at(december(19))
      failed = run_at(december(20), status: "failed")
      interrupted = run_at(december(21), status: "failed", error: "interrupted")
      skipped = run_at(december(22), status: "skipped", error: "already running")
      running = run_at(december(23, 11, 59), status: "running")

      read_at(now)

      expect(response).to have_http_status(:ok)
      expect(rows.size).to eq(5)
      expect([ finished, failed, interrupted, skipped, running ].map { part(it, "reason") })
        .to eq([ nil, "An unexpected error stopped it.", "Interrupted before it finished.", "Skipped: already running", nil ])
      expect(figures(failed)).to eq([ [ "Closed at", "20 Dec 2026 03:15 UTC" ] ])
      expect(row_of(running).at_css("details")).to be_nil
    end
  end

  # Thirty disclosures a page: each names its own run, so a list of controls tells them apart. Two runs can share a minute.
  it "gives each run's disclosure a name of its own, starting with the words it shows", :aggregate_failures do
    sign_in_as(admin)
    run_at(Time.utc(2026, 12, 23, 3, 15, 4), database_bytes: 1)
    run_at(Time.utc(2026, 12, 23, 3, 15, 41), database_bytes: 1)
    get admin_price_refreshes_path

    names = css_select(".c-runlog__details > summary").map { it.text.squish }
    expect(names).to eq([ "Run details, 23 Dec 2026 03:15:41 UTC", "Run details, 23 Dec 2026 03:15:04 UTC" ])
    expect(css_select(".c-runlog__details > summary .c-sr").size).to eq(2)
  end

  describe "its work (AC-4.2, FR-1)" do
    # The statements the prices database is sent and the run rows loaded while the page is read.
    def read_the_log
      recorder = StatementRecorder.new
      loads = []
      count = ->(event) { loads << event.payload[:record_count] if event.payload[:class_name] == "PriceRefreshRun" }
      ActiveSupport::Notifications.subscribed(count, "instantiation.active_record") do
        ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { get admin_price_refreshes_path }
      end
      [ recorder.statements.select { it.database == "prices" }.map(&:sql), loads.sum ]
    end

    it "queues no job (FR-1)" do
      sign_in_as(admin)
      run_at(Time.utc(2026, 1, 1, 10))

      expect { get admin_price_refreshes_path }.not_to have_enqueued_job
    end

    it "sends the prices database three statements for 1 run and for 200", :aggregate_failures do
      sign_in_as(admin)
      run_at(Time.utc(2026, 1, 1, 10))
      one, one_loaded = read_the_log
      PriceRefreshRun.insert_all(Array.new(199) { { price_source_id: source.id, status: "finished", started_at: Time.utc(2026, 1, 2, 10) + it.days } })
      many, many_loaded = read_the_log

      expect(response).to have_http_status(:ok)
      expect([ one.size, many.size ]).to eq([ 3, 3 ])
      expect((one + many).grep(/\A\s*(INSERT|UPDATE|DELETE)\b/i)).to be_empty
      expect([ one_loaded, many_loaded ]).to eq([ 1, 31 ])
    end
  end
end

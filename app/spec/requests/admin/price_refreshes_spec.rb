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

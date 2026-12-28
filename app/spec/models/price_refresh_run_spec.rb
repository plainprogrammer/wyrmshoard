require "rails_helper"

RSpec.describe PriceRefreshRun, type: :model do
  let(:source) { PriceSource.sync!(FakePriceSource) }
  let(:now) { Time.utc(2026, 11, 13, 12, 0, 0) }

  def run!(status: "running", job_id: "job-1", updated_at: now, **attributes)
    described_class.create!(price_source: source, status:, job_id:, started_at: updated_at, updated_at:, **attributes)
  end

  describe ".start!" do
    it "opens a running run with its job id and the time", :aggregate_failures do
      run = described_class.start!(source, job_id: "job-2", now:)

      expect(run).to have_attributes(status: "running", job_id: "job-2", started_at: now, run_on: nil, finished_at: nil)
    end

    it "records a skipped run, 'already running', while another run has recent progress (AC-4.1)", :aggregate_failures do
      busy = run!(updated_at: now - 5.minutes)

      skipped = described_class.start!(source, job_id: "job-2", now:)

      expect(skipped).to have_attributes(status: "skipped", error: "already running", finished_at: now)
      expect(busy.reload.status).to eq("running")
    end

    it "closes a run with no progress for STALL_AFTER as interrupted and goes ahead (AC-4.2)", :aggregate_failures do
      left = run!(updated_at: now - described_class::STALL_AFTER - 1.minute)

      run = described_class.start!(source, job_id: "job-2", now:)

      expect(left.reload).to have_attributes(status: "failed", error: "interrupted", finished_at: now)
      expect(run.status).to eq("running")
    end

    it "closes a running run that carries the starting job's own id (the queue re-ran it) (AC-4.2)", :aggregate_failures do
      left = run!(job_id: "job-1", updated_at: now - 1.minute)

      run = described_class.start!(source, job_id: "job-1", now:)

      expect(left.reload).to have_attributes(status: "failed", error: "interrupted")
      expect(run.status).to eq("running")
    end

    it "leaves another source's runs alone" do
      other = PriceSource.create!(key: "other", name: "Other", attribution: "text")
      elsewhere = described_class.create!(price_source: other, status: "running", started_at: now, updated_at: now - 1.hour)

      described_class.start!(source, job_id: "job-2", now:)

      expect(elsewhere.reload.status).to eq("running")
    end

    it "records the level on a run it opens and on one refused as already running", :aggregate_failures do
      opened = described_class.start!(source, job_id: "job-2", history_level: "tracked", now:)
      refused = described_class.start!(source, job_id: "job-3", history_level: "off", now:)

      expect(opened.reload).to have_attributes(status: "running", history_level: "tracked")
      expect(refused.reload).to have_attributes(status: "skipped", error: "already running", history_level: "off")
    end
  end

  describe "#skip!, #finish!, #fail!" do
    it "ends a run with its reason or counts", :aggregate_failures do
      a = run!.tap { it.skip!("v1 already applied", run_on: Date.new(2026, 11, 13)) }
      b = run!(job_id: "x").tap { it.finish!(unchanged: 3, repriced: 1, bogus: 9) }
      c = run!(job_id: "y").tap { it.fail!(RuntimeError.new("boom"), added: 2) }

      expect(a).to have_attributes(status: "skipped", error: "v1 already applied", run_on: Date.new(2026, 11, 13))
      expect(b).to have_attributes(status: "finished", unchanged: 3, repriced: 1)
      expect(c).to have_attributes(status: "failed", error: "RuntimeError: boom", added: 2)
      expect([ a, b, c ].map(&:finished_at)).to all(be_present)
    end
  end

  describe "the history figures (spec 119)" do
    it "stores the history figures with every write", :aggregate_failures do
      values = { history_rows: 3, tracked_printings: 2, bogus: 9 }
      runs = [ run!.tap { it.finish!(values) }, run!(job_id: "a").tap { it.fail!(RuntimeError.new("boom"), values) },
               run!(job_id: "b").tap { it.skip!("older", values:) }, run!(job_id: "c").tap { it.progress!(values) } ]

      expect(described_class::HISTORY).to eq(%i[history_rows tracked_printings])
      runs.each { expect(it.reload).to have_attributes(history_rows: 3, tracked_printings: 2) }
    end
  end

  describe "the measurements (spec 111)" do
    let(:measured) do
      { download_seconds: 1.5, processing_seconds: 2.5, file_bytes: 10, lines_read: 3, printings_matched: 2, removal_candidates: 4,
        start_memory_bytes: 100, peak_memory_bytes: 200, database_bytes: 8192, page_size: 4096, wal_bytes: 0, free_pages: 1,
        current_price_rows: 5, price_change_rows: 6 }
    end

    it "stores measurements beside the counts on finish, fail, skip and progress, and ignores other keys", :aggregate_failures do
      values = measured.merge(unchanged: 3, bogus: 9)
      runs = [ run!.tap { it.finish!(values) }, run!(job_id: "a").tap { it.fail!(RuntimeError.new("boom"), values) },
               run!(job_id: "b").tap { it.skip!("older", values:) }, run!(job_id: "c").tap { it.progress!(values) } ]

      expect(measured.keys).to eq(described_class::MEASUREMENTS)
      runs.each { expect(it.reload).to have_attributes(measured.merge(unchanged: 3)) }
      runs.last.progress!(lines_read: nil)
      expect(runs.last.reload).to have_attributes(lines_read: nil, file_bytes: 10)
    end

    it "leaves a run recorded already running, and one closed as interrupted, with no measurement (AC-2.3)", :aggregate_failures do
      stalled = run!(updated_at: now - described_class::STALL_AFTER - 1.minute)
      described_class.start!(source, job_id: "job-2", now:)
      busy = described_class.start!(source, job_id: "job-3", now:)
      nothing = described_class::MEASUREMENTS.map(&:to_s).index_with(nil)

      expect(stalled.reload).to have_attributes(status: "failed", error: "interrupted")
      expect(busy).to have_attributes(status: "skipped", error: "already running")
      expect([ stalled, busy.reload ].map { it.attributes.slice(*nothing.keys) }).to eq([ nothing, nothing ])
    end
  end

  describe ".current_run and .latest_run_on" do
    def file_run(status, version: "v1", languages: "en", run_on: Date.new(2026, 11, 13), **attributes)
      run!(status:, source_version: version, languages:, run_on:, **attributes)
    end

    def current(version: "v1", languages: "en") = described_class.current_run(source, version, languages)

    it "gives the finished run of this version and languages, in one statement", :aggregate_failures do
      finished = file_run("finished")
      found = nil

      statements = count_queries { found = current }

      expect(statements).to eq(1)
      expect(found).to eq(finished)
      expect([ current(version: "v2"), current(languages: "en,ja") ]).to eq([ nil, nil ])
    end

    it "gives nothing once a later run read another version or language set, though an earlier one matches (#632)", :aggregate_failures do
      file_run("finished")
      later = file_run("finished", languages: "en,ja")

      expect(current).to be_nil
      expect(current(languages: "en,ja")).to eq(later)

      newer = file_run("finished", version: "v2", languages: "en,ja")

      expect([ current(languages: "en,ja"), current(version: "v2", languages: "en,ja") ]).to eq([ nil, newer ])
    end

    it "gives nothing once a later run failed with a file date, interrupted or not (#632)", :aggregate_failures do
      file_run("finished")
      failed = file_run("failed", version: "v2", error: "Zlib::Error: cut short")

      expect(current).to be_nil

      failed.update!(error: "interrupted")

      expect(current).to be_nil
      expect(current(version: "v2")).to be_nil # a failed run never says a file was applied
    end

    it "passes over a later failed run with no file date, and skipped and running runs", :aggregate_failures do
      finished = file_run("finished")
      file_run("failed", version: "v2", run_on: nil)
      file_run("failed", version: "v2", run_on: nil, error: "interrupted")
      file_run("skipped", version: "v3")
      file_run("running", version: "v4")

      expect(current).to eq(finished)
    end

    it "asks about the given source's runs only" do
      file_run("finished")

      expect(described_class.current_run(PriceSource.sync!(OtherFakePriceSource), "v1", "en")).to be_nil
    end

    it "takes the latest run_on of finished and failed runs, never of skipped or running ones" do
      run!(status: "finished", job_id: "a", run_on: Date.new(2026, 11, 10))
      run!(status: "failed", job_id: "b", run_on: Date.new(2026, 11, 12))
      run!(status: "skipped", job_id: "c", run_on: Date.new(2026, 11, 14))
      run!(status: "running", job_id: "d", run_on: Date.new(2026, 11, 15))

      expect(described_class.latest_run_on(source)).to eq(Date.new(2026, 11, 12))
    end
  end

  describe ".latest_finished" do
    let(:other_source) { PriceSource.sync!(OtherFakePriceSource) }

    it "gives each source its finished run of the greatest id, in one statement", :aggregate_failures do
      run!(status: "finished", run_on: Date.new(2026, 11, 11))
      later = run!(status: "finished", run_on: Date.new(2026, 11, 12))
      run!(status: "failed", run_on: Date.new(2026, 11, 13))
      run!(status: "skipped", run_on: Date.new(2026, 11, 14))
      theirs = described_class.create!(price_source: other_source, status: "finished", run_on: Date.new(2026, 11, 9), started_at: now)
      found = nil

      statements = count_queries { found = described_class.latest_finished([ source.id, other_source.id ]) }

      expect(statements).to eq(1)
      expect(found).to eq(source.id => later, other_source.id => theirs)
    end

    it "leaves out a source with no finished run, and asks the given sources only", :aggregate_failures do
      run!(status: "failed", run_on: Date.new(2026, 11, 13))
      described_class.create!(price_source: other_source, status: "finished", run_on: Date.new(2026, 11, 9), started_at: now)

      expect(described_class.latest_finished([ source.id ])).to eq({})
      expect(described_class.latest_finished([])).to eq({})
    end
  end

  describe "#progress! and #heartbeat" do
    it "stores the counts, and a heartbeat touches the run at most once per HEARTBEAT_EVERY", :aggregate_failures do
      run = run!(updated_at: now - 1.hour)

      travel_to(now) { run.heartbeat(1, 10) }
      first = run.reload.updated_at
      travel_to(now + 10.seconds) { run.heartbeat }
      second = run.reload.updated_at
      travel_to(now + 31.seconds) do
        run.heartbeat
        run.progress!(unchanged: 4, malformed: 1)
      end

      expect([ first, second ]).to eq([ now, now ])
      expect(run.reload.updated_at).to be >= now + 31.seconds
      expect(run).to have_attributes(unchanged: 4, malformed: 1)
    end
  end
end

require "rails_helper"
require "rspec/core/sandbox"

# #553: a timed run on a busy machine is no measurement (spec/support/timing_load.rb). The timing specs themselves run only
# with SCANNER_TIMING=1, so their judgement is held here, with injected readings. An example whose outcome is the point runs
# in RSpec's sandbox, since a skip marks the running example.
RSpec.describe TimingLoad do
  def reading(one, five, fifteen) = TimingLoad::Reading.new(one, five, fifteen)

  # Runs one example that takes the `readings` and judges `bars` on 8 processors, after `before_bars`; returns what became of it.
  def outcome_of(bars, readings:, before_bars: -> { })
    output = StringIO.new
    sandboxed_apart do |config|
      config.output_stream = output
      group = RSpec.describe("a timed run") do
        include TimingLoad

        it("is judged", :aggregate_failures) do
          readings.each { |one_reading| note_load(one_reading) }
          instance_exec(&before_bars)
          expect_time_bars(bars, processors: 8)
        end
      end
      group.run(config.reporter)
      result = group.examples.first.execution_result
      { status: result.status, pending: result.pending_message, failure: result.exception&.message, output: output.string }
    end
  end

  # A sandbox whose failures stay its own: without this an aggregating outer example would collect them.
  def sandboxed_apart(&block)
    RSpec::Support.with_failure_notifier(RSpec::Support::DEFAULT_FAILURE_NOTIFIER) { RSpec::Core::Sandbox.sandboxed(&block) }
  end

  let(:met) { [ [ "preview", 12.0, 30 ], [ "apply write transaction", 3.9, 4 ] ] }
  let(:missed) { [ [ "preview", 12.0, 30 ], [ "apply write transaction", 4.38, 4 ] ] }

  describe ".parse" do
    it "reads the three averages as sysctl and as /proc/loadavg write them", :aggregate_failures do
      expect(described_class.parse("{ 16.77 8.31 5.03 }\n")).to eq(reading(16.77, 8.31, 5.03))
      expect(described_class.parse("0.52 0.58 0.59 1/467 12345\n")).to eq(reading(0.52, 0.58, 0.59))
    end

    it "gives nil for text without three averages" do
      expect(described_class.parse("")).to be_nil
    end
  end

  describe ".read" do
    it "reads the load of the machine the suite runs on" do
      expect(described_class.read).to have_attributes(one: a_value >= 0, five: a_value >= 0, fifteen: a_value >= 0)
    end

    it "gives nil where neither source answers" do
      expect(described_class.read(proc_file: "/nonexistent/loadavg", command: [ "/nonexistent/sysctl" ])).to be_nil
    end
  end

  describe "#note_load" do
    include described_class

    it "gives the words to print beside a measurement", :aggregate_failures do
      expect(note_load(reading(1.5, 8.25, 5))).to eq("load 1.50 8.25 5.00")
      expect(note_load(nil)).to eq("load unknown")
    end
  end

  describe "#expect_time_bars" do
    it "passes a quiet run that meets every bar" do
      expect(outcome_of(met, readings: [ reading(2, 3, 2) ])).to include(status: :passed)
    end

    it "fails a miss on a quiet machine, naming the bar and its figure", :aggregate_failures do
      outcome = outcome_of(missed, readings: [ reading(2, 3, 2) ])

      expect(outcome).to include(status: :failed)
      expect(outcome[:failure]).to include("apply write transaction: 4.38 s, bar under 4 s")
    end

    it "takes a miss as no measurement when the 5-minute load is over the processor count", :aggregate_failures do
      outcome = outcome_of(missed, readings: [ reading(9, 17, 10) ])

      expect(outcome).to include(status: :pending)
      expect(outcome[:pending]).to include("NOT A MEASUREMENT", "5-minute load reached 17.00 on 8 processors", "apply write transaction: 4.38 s, bar under 4 s")
    end

    it "goes by the highest 5-minute load read during the run" do
      expect(outcome_of(missed, readings: [ reading(1, 2, 2), reading(20, 12, 5), reading(3, 7, 5) ])).to include(status: :pending)
    end

    it "still judges a miss when only the 1-minute load is high" do
      expect(outcome_of(missed, readings: [ reading(30, 8, 4) ])).to include(status: :failed)
    end

    it "still judges a miss when the 5-minute load is at the processor count, not over it" do
      expect(outcome_of(missed, readings: [ reading(9, 8.0, 5) ])).to include(status: :failed)
    end

    it "still judges a miss when the load can't be read" do
      expect(outcome_of(missed, readings: [ nil ])).to include(status: :failed)
    end

    it "passes a loaded run that meets every bar, and says it ran loaded", :aggregate_failures do
      outcome = outcome_of(met, readings: [ reading(33, 22, 12) ])

      expect(outcome).to include(status: :passed)
      expect(outcome[:output]).to include("every time bar met on a loaded machine", "5-minute load reached 22.00 on 8 processors")
    end

    it "still fails a loaded run whose other expectations failed, and says it ran loaded", :aggregate_failures do
      wrong_count = -> { expect([ :lot ].size).to eq(2) }
      outcome = outcome_of(missed, readings: [ reading(9, 17, 10) ], before_bars: wrong_count)

      expect(outcome).to include(status: :failed)
      expect(outcome[:output]).to include("time bars missed on a loaded machine", "5-minute load reached 17.00 on 8 processors")
    end
  end
end

require "etc"

# Judges a timed run's time bars by how loaded the machine was (#553). The timing specs (run with SCANNER_TIMING=1) assert
# wall-clock bars, and on a busy machine the load misses them, which says nothing about the code. Load only makes code
# slower, so a bar met under load stands and the run passes, saying it ran loaded; only a miss under load is no
# measurement, and is skipped (RSpec shows it as pending) instead of failing. A miss on a quiet machine fails as before.
#
# A group includes it, keeps a reading beside each measurement (#note_load) and ends with #expect_time_bars.
#
# The 5-minute load decides, against the processor count, because the 1-minute figure alone predicts badly: #553's first
# miss started at 8 (5-minute 17) and its passing run at 33. The threshold is #553's proposal from those few runs, not a
# measured rule.
module TimingLoad
  # The 1, 5 and 15 minute load averages at one moment.
  Reading = Data.define(:one, :five, :fifteen) do
    # The words printed beside a measurement.
    def to_s = format("load %.2f %.2f %.2f", one, five, fifteen)
  end

  # Reads the machine's load from Linux's file, or from sysctl where there is none (macOS).
  #
  # @param proc_file [String] the file read when it is there
  # @param command [Array<String>] run when it isn't; by its full path, as a shell's PATH may lack /usr/sbin
  # @return [Reading, nil] nil where neither answers
  def self.read(proc_file: "/proc/loadavg", command: [ "/usr/sbin/sysctl", "-n", "vm.loadavg" ])
    parse(File.readable?(proc_file) ? File.read(proc_file) : IO.popen(command, &:read))
  rescue SystemCallError
    nil
  end

  # Takes the first three decimal figures of `text`, the form of both sources.
  #
  # @param text [String] what the file or the command gave
  # @return [Reading, nil] nil when the text holds fewer than three
  def self.parse(text)
    figures = text.scan(/\d+\.\d+/).first(3).map(&:to_f)
    Reading.new(*figures) if figures.size == 3
  end

  # Keeps `reading` for #expect_time_bars. Call it once before the first measurement and once after each.
  #
  # @param reading [Reading, nil] the load now; a spec of this module passes its own
  # @return [String] the words to print beside the measurement
  def note_load(reading = TimingLoad.read)
    load_readings << reading if reading
    reading ? reading.to_s : "load unknown"
  end

  # Asserts each bar, unless the run is no measurement: a bar is missed and the highest 5-minute load noted is over the
  # processor count. The example is then skipped from here, so call this after every other expectation. A run in which one
  # of those has already failed is not skipped, and fails. With no reading at all the bars are asserted.
  #
  # @param bars [Array<Array(String, Numeric, Numeric)>] each a label, the seconds measured and the bar they must be under
  # @param processors [Integer] the logical processors the load is held against
  # @return [void]
  def expect_time_bars(bars, processors: Etc.nprocessors)
    busiest = load_readings.map(&:five).max
    if busiest && busiest > processors
      judge_loaded(bars, format("the 5-minute load reached %.2f on %d processors", busiest, processors))
    end
    aggregate_failures do
      bars.each { |label, seconds, bar| expect(seconds).to be < bar, "#{label}: #{seconds.round(2)} s, bar under #{bar} s" }
    end
  end

  private

  def load_readings = @load_readings ||= []

  # A loaded run: skips it when a bar is missed, and otherwise says that it ran loaded. A run that has already failed is not
  # skipped; its time misses are listed with the failure, so it says here that they are no measurement.
  def judge_loaded(bars, load)
    missed = bars.reject { |_, seconds, bar| seconds < bar }.map { |label, seconds, bar| "#{label}: #{seconds.round(2)} s, bar under #{bar} s" }
    say = ->(words) { RSpec.configuration.reporter.message("#{words}: #{load}.") }
    return say.call("every time bar met on a loaded machine") if missed.empty?
    return say.call("time bars missed on a loaded machine, so they are no measurement; another expectation failed") if failed_already?

    skip "NOT A MEASUREMENT: #{load}, so these misses say nothing about the code (#{missed.join('; ')}). Run it again on a quiet machine."
  end

  # Whether an `:aggregate_failures` example holds a failure it hasn't raised yet. A skip would hide it: RSpec takes what is
  # raised after a skip for the expected failure, and shows the example as pending. The notifier is reached through
  # rspec-support's private `failure_notifier` and is then rspec-expectations' private aggregator;
  # spec/timing_load_spec.rb fails if an upgrade changes either.
  def failed_already?
    notifier = RSpec::Support.failure_notifier
    notifier.respond_to?(:failures) && (notifier.failures.any? || notifier.other_errors.any?)
  end
end

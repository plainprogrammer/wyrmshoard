require "rails_helper"

# The collector's own rules (spec 111): a figure that can't be taken is nil with one warning, and never an error of the run.
RSpec.describe Prices::RunMeasurements, type: :model do
  let(:measurements) { described_class.new }

  before { allow(Rails.logger).to receive(:warn) }

  it "warns once for each figure that fails, however often it fails", :aggregate_failures do
    measurements = described_class.new(memory: Class.new { def resident_bytes = raise(IOError, "no report") }.new)
    reader = Class.new { def lines_read = raise(IOError, "no lines") }.new

    2.times { measurements.lines_read(reader) }
    2.times { measurements.sample_memory }

    expect(measurements.values).to include(lines_read: nil, peak_memory_bytes: nil)
    expect(Rails.logger).to have_received(:warn).with("prices.refresh could not measure lines_read: IOError: no lines").once
    expect(Rails.logger).to have_received(:warn).with("prices.refresh could not measure memory: IOError: no report").once
  end

  it "takes a source that has read no line as 0, not as a failure (AC-1.4)", :aggregate_failures do
    measurements.lines_read(Class.new { def lines_read = 0 }.new)

    expect(measurements.values).to eq(lines_read: 0)
    expect(Rails.logger).not_to have_received(:warn)
  end

  it "stores the time also when the block raises (AC-1.7)", :aggregate_failures do
    expect { measurements.time(:download_seconds) { raise "cut off" } }.to raise_error("cut off")
    expect(measurements.values[:download_seconds]).to be >= 0
  end

  it "answers the block's value from a timed block" do
    expect(measurements.time(:download_seconds) { :path }).to eq(:path)
  end

  it "stores no size and warns nothing for a path that is no regular file", :aggregate_failures do
    measurements.file_size(Rails.root.join("tmp/no-such-file"))

    expect(measurements.values).to eq(file_bytes: nil)
    expect(Rails.logger).not_to have_received(:warn)
  end

  it "gives nil and one warning when the size can't be read", :aggregate_failures do
    allow(File).to receive(:size).and_call_original
    allow(File).to receive(:size).with(__FILE__).and_raise(Errno::EIO)

    2.times { measurements.file_size(__FILE__) }

    expect(measurements.values).to eq(file_bytes: nil)
    expect(Rails.logger).to have_received(:warn).with(/\Aprices\.refresh could not measure file_bytes: Errno::EIO: /).once
  end

  it "stores the sizes the database answers (AC-2.1)" do
    sizes = { page_size: 4096, database_bytes: 8192, wal_bytes: 0, free_pages: 0, current_price_rows: 2, price_change_rows: 3 }
    allow(Prices::DatabaseSize).to receive(:read).and_return(sizes)

    measurements.database

    expect(measurements.values).to eq(sizes)
  end

  it "stores no size, and warns once, when the database can't be read (AC-2.4)", :aggregate_failures do
    allow(Prices::DatabaseSize).to receive(:read).and_raise(IOError, "busy")

    2.times { measurements.database }

    expect(measurements.values).to eq({})
    expect(Rails.logger).to have_received(:warn).with("prices.refresh could not measure database_size: IOError: busy").once
  end
end

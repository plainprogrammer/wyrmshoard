require "rails_helper"

# The process's own memory, from a status file the suite writes itself (spec 111 decision 5).
RSpec.describe Prices::ProcessMemory, type: :model do
  let(:dir) { Pathname(Dir.mktmpdir) }

  after { FileUtils.rm_rf(dir) }

  def report(content) = dir.join("status").tap { it.binwrite(content) }.to_s

  describe "#resident_bytes" do
    it "reads the resident figure in bytes" do
      path = report("Name:\truby\nVmPeak:\t    9000 kB\nVmRSS:\t    2048 kB\nThreads:\t3\n")

      expect(described_class.new(path:).resident_bytes).to eq(2_097_152)
    end

    it "has no figure without a status file or a resident line (AC-3.2)", :aggregate_failures do
      expect(described_class.new(path: dir.join("missing").to_s).resident_bytes).to be_nil
      expect(described_class.new(path: report("Name:\truby\nVmPeak:\t9000 kB\n")).resident_bytes).to be_nil
    end

    it "reads past bytes that are not UTF-8" do
      path = report("Name:\t\xFF\nVmRSS:\t 2048 kB\n".b)

      expect(described_class.new(path:).resident_bytes).to eq(2_097_152)
    end
  end
end

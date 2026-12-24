# The resident memory of the process running a refresh, read from the status file Linux keeps (spec 111 decision 5). A
# system without the file has no figure; that is not an error.
#
# @see file:prices.md
class Prices::ProcessMemory
  # Where Linux reports a process's own memory.
  STATUS = "/proc/self/status"

  # @param path [String] the status file; the suite gives another
  def initialize(path: STATUS)
    @path = path
  end

  # The process's resident memory right now.
  #
  # @return [Integer, nil] bytes, or nil when there is no status file or it has no resident figure
  # @raise [SystemCallError] when the file is there and can't be read
  def resident_bytes
    return unless File.file?(@path)

    # Read as bytes: the report's process name need not be UTF-8, and matching an invalid string raises.
    kilobytes = File.binread(@path)[/^VmRSS:\s+(\d+)\s+kB/, 1]
    kilobytes && kilobytes.to_i * 1024
  end
end

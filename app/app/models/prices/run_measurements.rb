# What one refresh run measures (spec 111): holds the values as they are taken, so a run that ends any way keeps them.
# Nothing here raises: a figure that can't be taken is nil, with one warning per run and figure, because measuring must
# never change how a run ends.
#
# @see file:prices.md
class Prices::RunMeasurements
  # @param memory [#resident_bytes] the process's memory report
  def initialize(memory: Prices::ProcessMemory.new)
    @memory = memory
    @values = {}
    @warned = Set.new
  end

  # What has been measured so far, for the next write of the run row.
  #
  # @return [Hash{Symbol => Numeric, nil}] by `PriceRefreshRun::MEASUREMENTS` name
  def values = @values.dup

  # Stores a figure the refresh counted itself.
  #
  # @param name [Symbol]
  # @param value [Numeric]
  def []=(name, value)
    @values[name] = value
  end

  # Times the block with the monotonic clock and stores the seconds, also when the block raises.
  #
  # @param name [Symbol]
  # @return [Object] the block's value
  def time(name)
    started = clock
    yield
  ensure
    @values[name] = clock - started
  end

  # Stores `file_bytes`: the size of the path when it is a regular file, else nil with no warning.
  #
  # @param path [Pathname, String]
  def file_size(path)
    self[:file_bytes] = measure(:file_bytes) { File.file?(path) ? File.size(path) : nil }
  end

  # Stores `lines_read` from a source that reports it (`Prices::Sources`' optional `#lines_read`).
  #
  # @param reader [Object] the price source instance
  def lines_read(reader)
    return unless reader.respond_to?(:lines_read)

    self[:lines_read] = measure(:lines_read) { count!(reader.lines_read) }
  end

  # Samples memory as the figure applying starts from, and as the first candidate for the peak.
  def memory_at_start
    self[:start_memory_bytes] = sample_memory
  end

  # Samples memory and keeps the largest.
  #
  # @return [Integer, nil] this sample
  def sample_memory
    sample = measure(:memory) { @memory.resident_bytes }
    self[:peak_memory_bytes] = [ @values[:peak_memory_bytes], sample ].compact.max
    sample
  end

  # Stores the database's sizes, all or none. It counts the rows of the two large tables, so call it once, as a run
  # closes, and outside a transaction.
  def database
    sizes = measure(:database_size) { Prices::DatabaseSize.read }
    @values.merge!(sizes) if sizes
  end

  private
    # A clock that doesn't jump when the system's time is set (spec 111 FR-1).
    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    # The block's value, or nil when it raises. Only the first failure of a figure is logged: memory and the line count
    # are read at every batch, and a report that can't be read would otherwise fill the log.
    def measure(figure)
      yield
    rescue StandardError => error
      Rails.logger.warn("prices.refresh could not measure #{figure}: #{error.class}: #{error.message}") if @warned.add?(figure)
      nil
    end

    # A source's answer is its own code's, so it is checked before it can reach an integer column.
    def count!(lines)
      return lines if lines.nil? || (lines.is_a?(Integer) && lines >= 0)

      raise TypeError, "#lines_read answered #{lines.inspect}, not an Integer of 0 or more"
    end
end

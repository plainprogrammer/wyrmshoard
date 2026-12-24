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
    raise NotImplementedError
  end

  # Stores `file_bytes`: the size of the path when it is a regular file, else nil with no warning.
  #
  # @param path [Pathname, String]
  def file_size(path)
    raise NotImplementedError
  end

  # Stores `lines_read` from a source that reports it (`Prices::Sources`' optional `#lines_read`).
  #
  # @param reader [Object] the price source instance
  def lines_read(reader)
    raise NotImplementedError
  end

  # Samples memory as the figure applying starts from, and as the first candidate for the peak.
  def memory_at_start
    raise NotImplementedError
  end

  # Samples memory and keeps the largest.
  #
  # @return [Integer, nil] this sample
  def sample_memory
    raise NotImplementedError
  end

  # Stores the database's sizes, all or none.
  def database
    raise NotImplementedError
  end
end

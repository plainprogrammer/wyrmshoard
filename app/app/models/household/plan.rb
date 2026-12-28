# A plan a household can be on (spec 162, #393): a key, a name and its limits. The registry is code, not data: {ALL} is
# the one place a plan's name and limits are written, and a household stores only the key (`households.plan_key`), so a
# new plan needs no migration. It reads no network, database or environment, and holds no price. To learn what limits a
# household now, ask {Household#limits}, which asks the mode; this class answers only what a plan says.
#
# It sits under {Household} because `CollectionImport::Plan` would shadow a top-level `Plan` inside its namespace.
#
# @see file:tenancy-and-accounts.md
class Household::Plan
  # What a plan allows. +members+ is the most members a household may have and +entries+ the most distinct catalog entries
  # it may hold across its accounts, quantities not counted; nil is no limit for either. +margin+ is how far past +entries+
  # a household may still add, nil where +entries+ is (spec 174 decision 1). For +ai_quota+ 0 is none and nil is not yet
  # decided (spec 162), and nothing reads it yet.
  Limits = Data.define(:members, :entries, :margin, :ai_quota) do
    # The most different printings an addition may leave the household with; nil for no limit.
    #
    # @return [Integer, nil]
    def ceiling = entries && entries + margin
  end

  # @return [String] what a household stores
  attr_reader :key
  # @return [String] what a page calls the plan
  attr_reader :name
  # @return [Household::Plan::Limits]
  attr_reader :limits

  # @api private
  def initialize(key:, name:, members:, entries:, ai_quota:, margin: nil)
    @key = key
    @name = name
    @limits = Limits.new(members:, entries:, margin:, ai_quota:)
    freeze
  end

  # What applies to a household on no plan: no limit of any kind.
  UNLIMITED = Limits.new(members: nil, entries: nil, margin: nil, ai_quota: nil)

  # Every plan, in the order a list shows them. The figures, keys and names are the maintainer's ruling of 2026-12-26
  # (spec 162 decision 1), and Free's margin of 2026-12-27 (spec 174 decision 1).
  ALL = [
    new(key: "free", name: "Free", members: 1, entries: 500, margin: 50, ai_quota: 0),
    new(key: "collector", name: "Collector", members: 1, entries: nil, ai_quota: 0),
    new(key: "family", name: "Family", members: 6, entries: nil, ai_quota: 0),
    new(key: "collector_plus", name: "Collector Plus", members: 1, entries: nil, ai_quota: nil),
    new(key: "family_plus", name: "Family Plus", members: 6, entries: nil, ai_quota: nil)
  ].freeze

  # The plan a stored key names. The match is exact: no case folding and no trimming.
  #
  # @param key [Object] a key; anything that isn't one of them finds nothing
  # @return [Household::Plan, nil]
  def self.find(key) = ALL.find { it.key == key }
end

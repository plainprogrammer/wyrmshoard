class Session < ApplicationRecord
  # A session unused for this long is no session (spec 049 decisions 1 and 4); the cookie's lifetime is the same (decision 7).
  IDLE_LIMIT = 30.days
  # Use is recorded at most this often, so ordinary requests don't write (decision 2).
  STAMP_INTERVAL = 1.day
  # Expired sessions are deleted this many to a statement (decision 10).
  SWEEP_BATCH = 1_000

  belongs_to :user
  # The database removes these with the session (ON DELETE CASCADE): sessions also end through
  # delete_all (User#end_sessions!, user deletion), which runs no callbacks (spec 006 FR-4, FR-6; spec 117 AC-5.2).
  has_one :bulk_selection
  has_many :bulk_removals
  has_many :wish_acquisitions, class_name: "Wish::Acquisition"

  attribute :last_used_at, default: -> { Time.current }

  scope :expired, ->(now = Time.current) { where(last_used_at: ..(now - IDLE_LIMIT)) }

  # Deletes the expired sessions a batch at a time, each batch its own statement and so its own short write transaction
  # (spec 049 decision 10), and returns how many it deleted. Cross-tenant by nature: the instance runs it over every account's
  # sessions (.claude/rules/multi-tenancy.md). delete_all runs no callbacks on purpose: the database removes each session's
  # bulk selection, Undo and Got it record (ON DELETE CASCADE), as it does for User#end_sessions! (spec 006 FR-4, FR-6; spec
  # 117 AC-5.2).
  def self.sweep!(now: Time.current, batch: SWEEP_BATCH)
    deleted = 0
    while (ids = expired(now).limit(batch).pluck(:id)).any?
      deleted += where(id: ids).delete_all
    end
    deleted
  end

  # The collection this session reads and writes: the household collection when it was chosen (`shared_collection`) and
  # the user's household has one now, else the user's own (spec 123 decision 2). The choice is a yes or no, never an
  # account, so a person who has left the household or moved is in their own with nothing to clear. Pages ask
  # `Current.account`, which asks here once a request.
  #
  # @return [Account] one query when the household collection was chosen, none otherwise
  def working_account = (shared_collection && user.household_collection) || user.account

  # Whether this session chose the household collection and no longer reaches one: its user left the household or was
  # removed, and the session is owed the sentence that says so (spec 123 decision 15). A join, and the making of a
  # household collection for the person's household, take the choice back, so neither leaves it owed. Reads no row.
  #
  # @param account [Account] what the session resolves to now, `Current.account`
  # @return [Boolean]
  def left_household_collection?(account) = shared_collection && !account.shared?

  # Takes that sentence for one request, so that it is said once on each session: the choice is taken back by one
  # conditional `update_all`, which skips the model on purpose. Of two requests that loaded the choice, only the one whose
  # statement changes the row is told, and nothing else of the row changes, `updated_at` included. Clears the attribute on
  # this object without leaving it dirty. A session owed nothing costs no query; a busy database is logged, gives false and
  # leaves the sentence owed, for the next page to claim.
  #
  # @param account [Account] what the session resolves to now, `Current.account`
  # @return [Boolean] whether this request is the one to say it
  def claim_departure_notice(account)
    return false unless left_household_collection?(account)

    claimed = Session.where(id:, shared_collection: true).update_all(shared_collection: false)
    self.shared_collection = false
    clear_attribute_changes(%w[shared_collection])
    claimed == 1
  rescue ActiveRecord::StatementTimeout, SQLite3::BusyException => error
    Rails.logger.warn "household departure notice not claimed: #{error.class}"
    false
  end

  def expired?(now = Time.current) = last_used_at <= now - IDLE_LIMIT

  # Due for a new stamp: a day old, or later than now (the host's clock was set back, AC-2.8).
  def stale?(now = Time.current) = last_used_at <= now - STAMP_INTERVAL || last_used_at > now
end

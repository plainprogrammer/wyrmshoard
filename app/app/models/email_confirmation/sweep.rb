# Deletes the accounts made by public sign-up that nobody confirmed, so that they don't pile up or hold an address (spec
# 175 decision 10). It reads across accounts on purpose: it runs for the instance, from {EmailConfirmation::SweepJob}.
#
# Each delete is its own write transaction, which SQLite opens IMMEDIATE and which reads the user again past the query
# cache, so a user confirmed or given something after they were listed is kept.
#
# @see file:tenancy-and-accounts.md
module EmailConfirmation::Sweep
  # How long an account may wait (spec 175 decision 10).
  AGE = 7.days
  # Users listed at a time.
  BATCH = 100

  # Deletes every waiting user made at least {AGE} ago who is no admin, is alone in their household and holds nothing,
  # with their account and household. Deletes nothing unless confirmation can be sent. A delete that is refused is logged
  # with the user's id and skipped. Safe to run again.
  #
  # @param now [Time] what {AGE} is counted back from
  # @return [Integer] how many users were deleted
  # @raise [ActiveRecord::StatementTimeout, SQLite3::BusyException] when the database stays busy
  def self.call(now: Time.current)
    return 0 unless EmailConfirmation.can_send?

    cutoff = now - AGE
    deleted = 0
    # Walked once, in id order: asking again until none are left would never end on a user it keeps.
    listed(cutoff).find_each(batch_size: BATCH) { |user| deleted += 1 if delete(user.id, cutoff) }
    deleted
  end

  class << self
    private
      def listed(cutoff) = User.where(unconfirmed_since: ..cutoff)

      # `destroy!`, not `destroy`: inside this transaction the model's own rollback is swallowed where it is raised, so a
      # `false` would commit whatever its callbacks had written by then.
      def delete(id, cutoff)
        User.transaction do
          User.uncached do
            user = User.find_by(id:, unconfirmed_since: ..cutoff, admin: false)
            next false unless user&.only_member_of_household? && holds_nothing?(user)

            user.destroy!
            true
          end
        end
      rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::InvalidForeignKey => error
        Rails.logger.warn "unconfirmed account not deleted: user #{id}, #{error.class}"
        false
      end

      # "Holds nothing" (spec 175 Terms), of the user's own collection and of their household's.
      def holds_nothing?(user)
        [ user.account, user.household_collection ].compact.none? do |account|
          account.holds_something? || account.import_uploads.exists? || account.scanner_sittings.exists? ||
            account.number_entries.exists?
        end
      end
  end
end

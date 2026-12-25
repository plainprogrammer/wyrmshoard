# Sends the reset link somebody asked for (spec 126 decisions 7 to 9). The token is made here, when the mail is sent, so
# it is never in the queue's database, and the arguments hold no address.
#
# Not idempotent, on purpose: nothing is stored about a link, so a second run of the same job sends a second one, and
# both work until the password changes or their time is up.
#
# @see file:tenancy-and-accounts.md
class PasswordReset::DeliveryJob < ApplicationJob
  # The waits before the second and the third try of a delivery that failed for a passing reason (decision 8).
  WAITS = [ 15.seconds, 60.seconds ].freeze

  queue_as :default

  # No jitter: the three tries stay well inside the link's lifetime, and nothing else retries with them.
  retry_on PasswordReset::DeliveryDeferred, attempts: WAITS.size + 1,
    wait: ->(executions) { WAITS.fetch(executions - 1) }, jitter: 0

  # Sends one mail, or nothing when the feature is off, the asking is more than the link's lifetime old, there is no
  # such user or their stored address isn't exactly one mailbox.
  #
  # @param user_id [Integer, nil] whose link to send; nil when the address asked for is nobody's
  # @param asked_at [Time] when the link was asked for
  # @raise [PasswordReset::DeliveryFailed] when building or delivering the mail raised
  def perform(user_id, asked_at)
    return unless PasswordReset.available?
    return skip_late_asking(user_id) if asked_at < PasswordReset::LIFETIME.ago

    user = User.find_by(id: user_id)
    deliver_link_to(user) if user && one_mailbox?(user.email_address)
  end

  private
    # A queue that is backed up loses links without failing anything, so it says which user waited.
    def skip_late_asking(user_id)
      logger.warn "password reset mail for user #{user_id} not sent: the asking is too old" if user_id
    end

    # The mail library's parser, which delivery uses, as `WyrmsHoard::MailSettings` checks the sender: a stored value
    # that reads as two mailboxes or a group would send one user's link elsewhere.
    def one_mailbox?(address)
      list = Mail::AddressList.new(address)
      mailbox = list.addresses.first
      list.addresses.one? && list.group_names.empty? && !mailbox.local.to_s.empty? && !mailbox.domain.to_s.empty?
    rescue StandardError
      false # the parser's errors quote what they were given
    end

    def deliver_link_to(user)
      PasswordResetMailer.link(user, user.generate_token_for(:password_reset)).deliver_now
      logger.info "password reset mail sent to user #{user.id}"
    rescue StandardError => error
      logger.error "password reset mail to user #{user.id} failed: #{error.class}"
      # No cause: the original's message would be kept and logged with it.
      raise PasswordReset::DeliveryFailed.for(error), cause: nil
    end
end

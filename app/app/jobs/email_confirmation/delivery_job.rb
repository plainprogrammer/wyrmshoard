# Sends one of the two messages about confirming an address (spec 175 decision 5): the confirmation message, with its
# link, to a waiting account, or the already-registered message to a confirmed one. It mirrors
# {PasswordReset::DeliveryJob}: the token is made when the mail is sent, so it is never in the queue's database, and the
# arguments hold no address.
#
# Not idempotent, on purpose: nothing is stored about a link, so a second run of the same job sends a second one.
#
# @see file:tenancy-and-accounts.md
class EmailConfirmation::DeliveryJob < ApplicationJob
  # The waits before the second and the third try of a delivery that failed for a passing reason, as a reset mail's are
  # (spec 126 decision 8).
  WAITS = PasswordReset::DeliveryJob::WAITS

  queue_as :default

  # No jitter: the three tries stay well inside the link's lifetime, and nothing else retries with them.
  retry_on PasswordReset::DeliveryDeferred, attempts: WAITS.size + 1,
    wait: ->(executions) { WAITS.fetch(executions - 1) }, jitter: 0

  # Queues one message, and raises rather than let a caller answer as if it were on its way.
  #
  # @param kind [String] "confirmation" or "registered"
  # @param user_id [Integer, nil] whose message to send; nil for an address nobody has, which sends nothing
  # @return [void]
  # @raise [ActiveJob::EnqueueError] or the adapter's own enqueue error, when the job was not queued
  def self.enqueue!(kind, user_id)
    perform_later(kind, user_id, Time.current) do |job|
      # A failed queue insert returns false, and a `before_enqueue` that aborts leaves no error to raise.
      unless job.successfully_enqueued?
        raise job.enqueue_error || ActiveJob::EnqueueError.new("email confirmation job was not queued")
      end
    end
    nil
  end

  # Sends one mail, or nothing when it can't be sent, the asking is more than a link's lifetime old, there is no such
  # user, their stored address isn't exactly one mailbox, or the kind no longer fits them.
  #
  # @param kind [String] "confirmation", only to a waiting user, or "registered", only to a confirmed one
  # @param user_id [Integer, nil]
  # @param asked_at [Time] when the message was asked for
  # @raise [PasswordReset::DeliveryFailed] when building or delivering the mail raised
  def perform(kind, user_id, asked_at)
    return unless EmailConfirmation.can_send?
    return skip_late_asking(user_id) if asked_at < EmailConfirmation::LIFETIME.ago

    user = User.find_by(id: user_id)
    deliver(kind, user) if user && Mailbox.one?(user.email_address)
  end

  private
    # A queue that is backed up loses messages without failing anything, so it says which user waited.
    def skip_late_asking(user_id)
      logger.warn "email confirmation mail for user #{user_id} not sent: the asking is too old" if user_id
    end

    def deliver(kind, user)
      message = message_for(kind, user)
      return unless message

      message.deliver_now
      logger.info "#{kind} mail sent to user #{user.id}"
    rescue StandardError => error
      logger.error "#{kind} mail to user #{user.id} failed: #{error.class}"
      # No cause: the original's message would be kept and logged with it.
      raise PasswordReset::DeliveryFailed.for(error, what: "Confirmation"), cause: nil
    end

    def message_for(kind, user)
      case kind
      when "confirmation" then EmailConfirmationMailer.link(user, user.generate_token_for(:email_confirmation)) if user.unconfirmed?
      when "registered" then EmailConfirmationMailer.already_registered(user) unless user.unconfirmed?
      end
    end
end

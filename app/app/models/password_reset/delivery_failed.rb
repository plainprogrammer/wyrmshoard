require "net/smtp" # the mail server's errors, which nothing else has loaded when a job first fails

# What a failed mail of an account, a reset or a confirmation (spec 175), is recorded as, in place of whatever was raised:
# a mail error's message can quote the recipient, and it would be kept on the failed job and written to the log (spec 126
# decision 9).
#
# @see file:tenancy-and-accounts.md
class PasswordReset::DeliveryFailed < StandardError
  # The reasons that pass, so the job tries again (decision 8): the server unreachable or not answering, and a temporary
  # refusal. Every other failure would fail the same way a minute later.
  PASSING = [
    Net::OpenTimeout, Net::ReadTimeout, Errno::ECONNREFUSED, Errno::ECONNRESET, Errno::EHOSTUNREACH, Errno::ENETUNREACH,
    SocketError, EOFError, Net::SMTPServerBusy
  ].freeze

  # The error to raise in place of another. Raise it with `cause: nil`, or the original travels with it.
  #
  # @param error [StandardError] what building or delivering the mail raised
  # @param what [String] which mail the message names
  # @return [PasswordReset::DeliveryFailed] a {PasswordReset::DeliveryDeferred} for a passing reason; its message holds
  #   the error's class and the server's three-digit status where there is one, and nothing the error said
  def self.for(error, what: "Password reset")
    # Only the SMTP errors carry a reply. Its first three characters are the server's text when it sent no number.
    status = error.response&.status.to_s[/\A\d{3}\z/] if error.respond_to?(:response)
    kind = PASSING.any? { error.is_a?(it) } ? PasswordReset::DeliveryDeferred : self
    kind.new("#{what} mail could not be delivered (#{[ error.class, status ].compact.join(' ')})")
  end
end

# The password reset message (spec 126 AC-1.4), the only mail the app sends. Its links come from `WYRMS_HOARD_URL`,
# never from a request.
#
# Sent by {PasswordReset::DeliveryJob} and nothing else, which replaces any error it raises.
class PasswordResetMailer < ApplicationMailer
  # The message holding one user's link.
  #
  # @param user [User] whose stored address is written to
  # @param token [String] a live reset token of that user's
  # @return [ActionMailer::MessageDelivery] built when it is delivered
  def link(user, token)
    @instance_url = root_url(**PasswordReset.url_options)
    @link = PasswordReset.link_for(token)
    @minutes = PasswordReset::LIFETIME.in_minutes.to_i
    mail to: user.email_address, subject: "Reset your Wyrm's Hoard password"
  end
end

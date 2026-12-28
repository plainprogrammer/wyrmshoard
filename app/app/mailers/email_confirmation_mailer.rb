# The two messages about confirming an address (spec 175 decision 5). Neither holds anything the person who typed the
# address chose: no name, no other text of theirs. Their links come from `WYRMS_HOARD_URL`, never from a request.
#
# Sent by {EmailConfirmation::DeliveryJob} and nothing else, which replaces any error it raises.
class EmailConfirmationMailer < ApplicationMailer
  # The message holding one waiting user's link.
  #
  # @param user [User] whose stored address is written to
  # @param token [String] a live confirmation token of that user's
  # @return [ActionMailer::MessageDelivery] built when it is delivered
  def link(user, token)
    @instance_url = root_url(**PasswordReset.url_options)
    @link = EmailConfirmation.link_for(token)
    @hours = EmailConfirmation::LIFETIME.in_hours.to_i
    mail to: user.email_address, subject: "Confirm your email for Wyrm's Hoard"
  end

  # The message saying an account already uses the address, for a confirmed user whose address was typed into sign-up or
  # "Send again".
  #
  # @param user [User] whose stored address is written to
  # @return [ActionMailer::MessageDelivery] built when it is delivered
  def already_registered(user)
    @instance_url = root_url(**PasswordReset.url_options)
    @sign_in_url = new_session_url(**PasswordReset.url_options)
    @reset_url = new_password_reset_url(**PasswordReset.url_options)
    mail to: user.email_address, subject: "You already have a Wyrm's Hoard account"
  end
end

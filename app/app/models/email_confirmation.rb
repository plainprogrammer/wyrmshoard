# Confirming the address of an account made by public sign-up, on a hosted instance (spec 175). The one reader of whether
# confirmation is on and whether its mail can be sent, for pages, controllers and jobs. The link is built as the password
# reset link is (spec 126): signed, expiring, stored nowhere, its token in the fragment.
#
# @see file:tenancy-and-accounts.md
module EmailConfirmation
  # How long a link works (spec 175 decision 6).
  LIFETIME = 24.hours

  # Whether a new account must confirm its address: on a hosted instance (decision 1).
  #
  # @return [Boolean]
  def self.on? = Hosted.on?

  # Whether confirmation is on and its mail can be sent (the test of spec 126 decision 1).
  #
  # @return [Boolean]
  def self.can_send? = on? && PasswordReset.available?

  # Whether confirmation is on with no way to send, so public sign-up is closed (decision 15).
  #
  # @return [Boolean]
  def self.blocked? = on? && !PasswordReset.available?

  # The link to email for a token, built from the instance's address, never from a request. The token is in the fragment.
  #
  # @param token [String]
  # @return [String]
  def self.link_for(token)
    Rails.application.routes.url_helpers.edit_email_confirmation_url(**PasswordReset.url_options, anchor: "token=#{token}")
  end

  # The token in what a person sent, a pasted link included, read as a reset link is.
  #
  # @param entered [Object]
  # @return [String] "" when there is nothing usable
  def self.token_in(entered) = PasswordReset.token_in(entered)

  # The waiting user a live confirmation token belongs to. "" runs no query.
  #
  # @param token [String]
  # @return [User, nil] nil for a dead token and for a user already confirmed
  def self.user_for(token)
    return if token.empty?

    user = User.find_by_token_for(:email_confirmation, token)
    user if user&.unconfirmed?
  end
end

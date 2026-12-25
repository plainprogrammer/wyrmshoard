# Password reset by email (spec 126): whether this instance offers it, how long a link works, and the link's shape.
# The token itself is User's (`generates_token_for :password_reset`).
#
# @see file:tenancy-and-accounts.md
module PasswordReset
  # How long a link works (spec 126 decision 3; ruling P2).
  LIFETIME = 30.minutes

  # Whether this instance offers password reset by email.
  #
  # @return [Boolean] true when SMTP is configured and the instance knows its address (decision 1)
  def self.available? = Rails.configuration.x.mail_delivery == true && !url_options.nil?

  # The instance's address, as URL helpers take it.
  #
  # @return [Hash, nil] the protocol, host and port of `WYRMS_HOARD_URL`, or nil when it is unset
  def self.url_options = Rails.configuration.x.instance_url

  # Whether the operator set up mail and left the address out, which the boot warns about.
  #
  # @return [Boolean] true when mail is configured and only the address is missing
  def self.url_missing? = Rails.configuration.x.mail_delivery == true && url_options.nil?

  # The link to email for a token: the token is in the fragment, which no browser sends to a server (decision 4).
  #
  # @param token [String]
  # @return [String] a full address, built from the instance's setting and never from a request
  def self.link_for(token) = raise(NotImplementedError)

  # Reads the token out of what a person sent, a pasted link and its wrappings included.
  #
  # @param entered [Object] what the "Reset link" field sent: the token or a whole link
  # @return [String] the token, tidied, or "" when there is nothing usable
  def self.token_in(entered) = raise(NotImplementedError)

  # Finds whose live token this is; "" runs no query.
  #
  # @param token [String]
  # @return [User, nil]
  def self.user_for(token) = raise(NotImplementedError)
end

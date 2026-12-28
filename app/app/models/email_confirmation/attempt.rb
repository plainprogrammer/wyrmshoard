# One submission of the confirm page (spec 175 decision 4): only the right password with a live link confirms, and then
# makes a session of that user. A dead link is answered before any password is checked.
#
# The password is checked before the transaction opens, since that takes long enough to hold up every other writer, so
# the link is looked up again inside it: another submission of the link, or a change of the password or the address, may
# have landed meanwhile, and then nothing is written.
#
# It needs no `Current.account`, signs no browser in (the caller adopts {#session}), and is good for one `save`.
#
# @example
#   attempt = EmailConfirmation::Attempt.new(token: params[:token], password: params[:password])
#   attempt.save # => :confirmed, :dead_link or :wrong_password
#
# @see file:tenancy-and-accounts.md
class EmailConfirmation::Attempt
  # @return [String] the token read out of what was sent, or ""
  attr_reader :token

  # @return [Session, nil] the session made by a `save` that gave `:confirmed`, else nil
  attr_reader :session

  # @param token [Object] what the "Confirmation link" field sent: the token or a whole link
  # @param password [Object] the password as sent; one that isn't a String counts as blank
  def initialize(token:, password:)
    @token = EmailConfirmation.token_in(token)
    @password = password.is_a?(String) ? password : ""
  end

  # Confirms the address and makes the session, if the token is live and the password is that account's.
  #
  # @return [Symbol] `:confirmed`; `:dead_link` when the token is expired, altered, empty or used, or its user,
  #   password or address has gone or changed; or `:wrong_password`. Only `:confirmed` writes.
  def save
    user = EmailConfirmation.user_for(token)
    return :dead_link unless user
    return :wrong_password unless user.authenticate(@password)

    confirm(user)
  end

  private
    def confirm(user)
      User.transaction do
        # Past the query cache, which still holds the user as `save` first read it.
        fresh = User.uncached { EmailConfirmation.user_for(token) }
        next :dead_link unless fresh

        fresh.confirm!
        # On the object whose password was checked: a reloaded one would pass with a password nobody checked.
        @session = user.start_session
        :confirmed
      end
    end
end

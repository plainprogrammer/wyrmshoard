# One submission of a new password with a reset token (spec 126 FR-2): it checks the token, checks and hashes the
# password, then writes the digest and ends every session of that user in one transaction. A dead link is answered before
# anything is hashed.
#
# The password is hashed before the transaction opens, since that takes long enough to hold up every other writer, so the
# token is checked again inside it: another submission of the link, or another password change, may have landed
# meanwhile, and then nothing is written.
#
# It needs no `Current.account`, signs nobody in or out, and is good for one `save`.
#
# @example
#   change = PasswordReset::Change.new(token: params[:token], password: params[:password],
#     password_confirmation: params[:password_confirmation])
#   change.save # => :changed, :dead_link or :invalid
#
# @see file:tenancy-and-accounts.md
class PasswordReset::Change
  # @return [User, nil] whose token it was, holding the field errors after `:invalid`; nil before `save` and for a token
  #   that is no user's
  attr_reader :user

  # @return [String] the token read out of what was sent, or ""
  attr_reader :token

  # @param token [Object] what the "Reset link" field sent: the token or a whole link
  # @param password [Object] the new password as sent; one that isn't a String counts as blank
  # @param password_confirmation [Object] the same, typed again
  def initialize(token:, password:, password_confirmation:)
    @token = PasswordReset.token_in(token)
    @password = string(password)
    @password_confirmation = string(password_confirmation)
  end

  # Sets the password, if the token is live and the password can be set.
  #
  # @return [Symbol] `:changed`; `:dead_link` when the token is expired, altered, empty or used, or its user, password
  #   or address has gone or changed; or `:invalid`, with the errors on {#user} and nothing written
  # @raise [ActiveRecord::RecordInvalid] when the stored user fails another of its validations, as any save of it would
  def save
    @user = PasswordReset.user_for(token)
    return :dead_link unless user
    return :invalid unless password_accepted?

    write
  end

  private
    def string(value) = value.is_a?(String) ? value : ""

    # Sets the password on the user, which hashes it, and reports whether its own two fields passed.
    def password_accepted?
      # The setter ignores "", which would leave the old password to pass validation.
      if @password.blank?
        user.errors.add(:password, "must be at least #{User::PASSWORD_MINIMUM} characters")
        return false
      end

      user.password = @password
      user.password_confirmation = @password_confirmation
      user.valid?
      %i[password password_confirmation].all? { user.errors[it].empty? }
    end

    def write
      User.transaction do
        # Past the query cache, which still holds the user as `save` first read it.
        fresh = User.uncached { PasswordReset.user_for(token) }
        next :dead_link unless fresh

        # A password set from the link proves the address, so it confirms a waiting account (spec 175 decision 11).
        fresh.update!(password_digest: user.password_digest, unconfirmed_since: nil)
        fresh.end_sessions!
        :changed
      end
    end
end

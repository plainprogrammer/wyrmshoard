# Sign-up: creates the first admin on an empty instance, or a regular user while sign-up is open
# (spec 004 AC-3.2, AC-3.4, AC-4.1, AC-4.2). The check and the insert share one IMMEDIATE write
# transaction, so two submissions can't both become the first admin, or both make an account for one
# address. The check there reads past the query cache: a request that asked {.open?} first holds that
# answer, which may be out of date.
#
# Where an address must be confirmed (spec 175), only {#save} makes the first user; everyone after goes
# through {#acceptable?} and {#save_unconfirmed}, which make an account that waits and answer alike
# for an address that is in use.
#
# @see file:tenancy-and-accounts.md
class Registration
  PERMITTED = %i[name email_address password password_confirmation].freeze

  attr_reader :user

  # Whether the sign-up form is offered: always to the first user, then while the instance has sign-up open and, where
  # an address must be confirmed, can send the mail for it (spec 175 decision 15). Writes nothing but the settings row
  # on its first read.
  #
  # @return [Boolean]
  def self.open? = !User.exists? || (!EmailConfirmation.blocked? && InstanceSetting.current.sign_up_open?)

  # Builds the user from a submission, which digests the password.
  #
  # @param params [#to_h] the submission; only {PERMITTED} is read
  def initialize(params)
    # A sign-up field that isn't text counts as blank (spec 175 FR-1).
    attributes = params.to_h.symbolize_keys.slice(*PERMITTED).transform_values { it.is_a?(String) ? it : "" }
    # has_secure_password compares a confirmation only when one is sent, and AC-4.1 asks for a matching one: a sign-up
    # that omits the field is checked as the empty confirmation it is, so it gets a mismatch's error (AC-4.3; #230).
    attributes[:password_confirmation] = attributes[:password_confirmation].to_s
    @user = User.new(attributes)
    @closed = false
  end

  # Whether a save found sign-up closed.
  #
  # @return [Boolean]
  def closed? = @closed

  # Creates a confirmed user if nobody has signed up yet, or if sign-up is open and no address has to be confirmed.
  #
  # @return [User, false] false when the user is invalid, or sign-up is closed, which {#closed?} then says
  def save
    User.uncached { create_user }.then { |result| result.is_a?(User) ? result : false }
  end

  # Whether the fields would be taken, saying nothing of whether the address is in use (spec 175 AC-1.4): the errors
  # are left on {#user}, never the one of a used address. Asked once, then remembered. Writes nothing; queries the
  # database.
  #
  # @return [Boolean]
  def acceptable?
    return @acceptable if defined?(@acceptable)

    user.valid?
    drop_the_used_address if user.errors.of_kind?(:email_address, :taken)
    @acceptable = user.errors.empty?
  end

  # Makes a waiting account for a new address, and for one in use changes nothing (spec 175 decision 3). The lookup and
  # the insert share one write transaction, past the query cache, so of two submissions for one new address the second
  # finds the first's account. Enqueues nothing: the caller sends the message the answer names, after this returns.
  # Call it only when {#acceptable?}.
  #
  # @return [Array(String, Integer), Symbol] the kind of message to send and whose it is ("confirmation" for a new or a
  #   waiting account, "registered" for a confirmed one), or :closed when sign-up is closed, whatever the address,
  #   which {#closed?} then says
  # @raise [ActiveRecord::RecordInvalid] when a new user is invalid, having made nothing
  def save_unconfirmed
    User.uncached do
      User.transaction do
        # Asked before the address is looked up, so sign-up closed since the caller asked {.open?} is answered alike.
        next closed unless InstanceSetting.current.sign_up_open?

        existing = User.find_by(email_address: user.email_address)
        next [ existing.unconfirmed? ? "confirmation" : "registered", existing.id ] if existing

        user.admin = false
        user.unconfirmed_since = Time.current
        user.save!
        [ "confirmation", user.id ]
      end
    end
  end

  private
    # The model doesn't ask how a used address is written, so it is asked here: a used one is answered as an unused one.
    def drop_the_used_address
      user.errors.delete(:email_address, :taken)
      return if user.errors.include?(:email_address) || Mailbox.plain?(user.email_address)

      user.errors.add(:email_address, User.address_message(user.email_address))
    end

    def closed
      @closed = true
      :closed
    end

    def create_user
      User.transaction do
        first = !User.exists?
        next @closed = true unless first || (!EmailConfirmation.on? && InstanceSetting.current.sign_up_open?)

        user.admin = first
        next unless user.save

        InstanceSetting.current.update!(sign_up_open: false) if first
        user
      end
    end
end

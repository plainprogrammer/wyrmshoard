class User < ApplicationRecord
  include DisplayName

  PASSWORD_MINIMUM = 12
  # What follows "Name" under the field (spec 148).
  NAME_ERRORS = {
    blank: :blank,
    control: "can't contain control characters",
    direction: "can't contain hidden text direction characters. Type it again rather than pasting.",
    too_long: :too_long
  }.freeze
  # One "@" with text on both sides and no whitespace (spec 004 AC-4.3).
  EMAIL_FORMAT = /\A[^@\s]+@[^@\s]+\z/
  # What follows "Email" under the field for an address that isn't taken as written.
  ADDRESS_MESSAGE = "must look like name@example.com"
  # The same for one holding characters outside ASCII, which may well look like that, so it says what to type (the
  # maintainer's ruling of 2026-12-27).
  NON_ASCII_ADDRESS_MESSAGE = "can't hold accented or hidden characters. Type it again with a to z, digits and " \
    "punctuation; write a domain that has other letters in its xn-- form"
  COLLECTION_VIEWS = %w[grid table].freeze

  # Rails' own reset token, 15 minutes over part of the salt, is replaced by the one below (spec 126 decision 3).
  has_secure_password reset_token: false
  # What a password reset link carries: signed, expiring and stored nowhere. Its payload can be read by whoever holds it,
  # so it takes one digest of the salt and the address, never either; a change of one of them ends the token.
  generates_token_for :password_reset, expires_in: PasswordReset::LIFETIME do
    Digest::SHA256.hexdigest("#{password_salt}\n#{email_address}").first(16)
  end
  # What a confirmation link carries (spec 175 decision 6), built as the reset token is, with a purpose of its own. A
  # change of the password or the address ends it, and so does confirming, which empties `unconfirmed_since`.
  generates_token_for :email_confirmation, expires_in: EmailConfirmation::LIFETIME do
    Digest::SHA256.hexdigest("#{password_salt}\n#{email_address}\n#{unconfirmed_since&.utc&.iso8601(6)}").first(16)
  end
  # Deleted without callbacks (Membership refuses a direct destroy; the database would cascade it anyway), before the user's row.
  has_one :membership, dependent: :delete, inverse_of: :user, autosave: true
  belongs_to :account, dependent: :destroy
  has_many :sessions, dependent: :delete_all

  normalizes :email_address, with: ->(email) { email.strip.downcase }

  validates :email_address, presence: true, uniqueness: { message: "is already used" },
    format: { with: EMAIL_FORMAT, message: ADDRESS_MESSAGE, allow_blank: true }
  # Only a change is asked, so a user whose stored address was taken otherwise is still saved (spec 175 decision 16). The
  # one check of every path that makes or changes an address: none asks for itself.
  validate :address_is_plainly_written, if: :email_address_changed?
  validates :password, length: { minimum: PASSWORD_MINIMUM, message: "must be at least #{PASSWORD_MINIMUM} characters" },
    allow_nil: true
  validates :collection_view, inclusion: { in: COLLECTION_VIEWS }

  validates :membership, presence: true, on: :create
  # Only when both are loaded (a new user, or a user a caller loaded both for): an update of a signed-in user, whose account the
  # session loads, must not read a household (spec 090 Story 4, AC-4.5). `association_cached?` first: `association(:membership)` would
  # otherwise create the association instance, and the next validation's autosave check would then read it.
  validate :membership_is_in_the_accounts_household, if: -> { association_cached?(:membership) && association(:membership).loaded? && association(:account).loaded? }

  # A household collection is nobody's own (spec 123 decision 1). Only when the account is loaded, as above: the check
  # reads no row of its own.
  validate :account_is_personal, if: -> { association(:account).loaded? && account }

  before_validation :build_account_and_household, on: :create, unless: :account
  before_destroy :keep_a_manager_for_the_others, prepend: true
  # Prepended for a second reason: it asks whether the user is their household's only member, which the membership's own
  # dependent delete, registered above, would otherwise have answered "no" to before this ran.
  before_destroy :keep_a_member_for_the_household_collection, prepend: true
  # After the two refusals above. The database restricts the delete of a user who still has working state, and only the
  # models release a stored upload's file (spec 123 decision 9, AC-3.7).
  before_destroy :discard_working_state
  after_destroy :remove_an_empty_household # after the account's, which `belongs_to … dependent: :destroy` registers above

  validate :keeps_an_admin, on: :update, if: -> { admin_changed?(from: true, to: false) }

  scope :admins, -> { where(admin: true) }

  # What follows "Email" under the field for an address refused by the plain-address rule (spec 175 decision 16).
  #
  # @param address [String] the refused address
  # @return [String] what to type, for one holding characters outside ASCII; else the form an address takes
  def self.address_message(address) = address.to_s.ascii_only? ? ADDRESS_MESSAGE : NON_ASCII_ADDRESS_MESSAGE

  def initial = name.to_s.first.to_s.upcase

  def end_sessions! = sessions.delete_all

  # Whether this account, made by public sign-up, still has to confirm its address (spec 175). Reads this object only.
  #
  # @return [Boolean]
  def unconfirmed? = unconfirmed_since.present?

  # Whether this account may not be signed in to: still waiting while confirmation is on (spec 175 decision 2). Reads this
  # object only, so sign-in asks it of the user it has just authenticated at no cost.
  #
  # @return [Boolean]
  def held_back? = unconfirmed? && EmailConfirmation.on?

  # Marks a waiting user's address as confirmed. One conditional statement that skips the model on purpose: a user who
  # fails another validation must still be able to sign in (spec 175 decision 13). Writes nothing for a confirmed user, so
  # calling it twice is safe, and safe inside a transaction. Leaves this object confirmed and not dirty.
  #
  # @return [void]
  def confirm!
    return unless unconfirmed?

    now = Time.current
    User.where(id:).where.not(unconfirmed_since: nil).update_all(unconfirmed_since: nil, updated_at: now)
    self.unconfirmed_since = nil
    self.updated_at = now
    clear_attribute_changes(%w[unconfirmed_since updated_at])
  end

  # Makes a session for this user, unless their password has changed or they have been deleted since this object read
  # them: whoever knew only the old password must not keep a session through the change that ends them all (#561). One
  # transaction, which SQLite opens IMMEDIATE, reads the stored digest again, past the query cache, and inserts, so no
  # password change can commit between the two. A change that commits later ends this session with the others.
  #
  # A waiting user gets none while confirmation is on, and is confirmed by the write that makes their session while it is
  # off, so an account that is used is never waiting (spec 175 decisions 2 and 13). The mark is read with the digest, so
  # an object loaded before a confirmation gets its session. Every session of the app is made here.
  #
  # Call it on the object whose password was checked or set; a reloaded one would pass with a password nobody checked.
  #
  # @return [Session, nil] nil when it made none
  # @see file:tenancy-and-accounts.md
  def start_session
    transaction do
      digest, waiting = User.uncached { User.where(id:).pick(:password_digest, :unconfirmed_since) }
      next unless digest == password_digest

      if waiting
        next if EmailConfirmation.on?

        confirm!
      end
      sessions.create!
    end
  end

  # The household collection of the household the user is in now, with the household loaded for its name. Read through
  # the membership's row and never the `membership` association, which may hold the household a join has since left.
  # One query at each call.
  #
  # @return [Account, nil] nil when the household has none
  def household_collection = household_collections.eager_load(:household).take

  # Whether the household collection is something to tell apart from the user's own: it exists, and the household has two
  # or more members or the collection holds something (spec 123 decision 4). One query at each call. Pages ask
  # `Current.households_show?`, which also counts a session that works in it.
  #
  # @return [Boolean]
  def household_collection_shows?
    with_others = household_collections.where("(SELECT COUNT(*) FROM memberships others WHERE others.household_id = accounts.household_id) > 1")
    with_others.or(household_collections.holding_something).exists?
  end

  # Takes the notice a removal left, so that its page is the only one to say it (spec 122 decision 7): the name of the
  # household this user was removed from, once. The stored name is cleared by one conditional `update_all`, which skips
  # the model on purpose: of two requests (two tabs) that loaded the name, only the one whose statement changes the row is
  # given it, and nothing else of the row changes, `updated_at` included, as a `save` would change it. Clears the attribute
  # on this object without leaving it dirty. A user owed nothing costs no query; a busy database is logged, gives nil and
  # leaves the notice owed, for the next page to claim.
  #
  # @return [String, nil]
  def claim_household_removal
    name = removed_from_household
    return if name.blank?

    claimed = User.where(id:, removed_from_household: name).update_all(removed_from_household: nil)
    self.removed_from_household = nil
    clear_attribute_changes(%w[removed_from_household])
    name if claimed == 1
  rescue ActiveRecord::StatementTimeout, SQLite3::BusyException => error
    Rails.logger.warn "household removal notice not claimed: #{error.class}"
    nil
  end

  # Who would be left without a manager if this user were deleted: the other members, in the order the household page
  # lists them, when this user is the only manager of a household that has others (spec 090 decision 7, spec 120
  # decision 14); else no one. The one test of that: the delete's refusal and the admin's words both ask it. Writes
  # nothing; queries the database at each call, past the query cache and never through the `membership` association: a
  # second manager can give the role up at any moment, and a role the request read before then would let the last manager
  # be deleted (spec 130 decision 8).
  #
  # @return [Array<User>]
  def members_stranded_by_delete
    self.class.uncached do
      held = Membership.find_by(user_id: id)
      next [] unless held&.last_manager?

      held.household.memberships.where.not(id: held.id).includes(:user).order(:created_at, :id).map(&:user)
    end
  end

  # Whether deleting this user would leave a household collection that holds something with no member to reach it: they
  # are their household's only member and its collection has a copy, a place, a deck or a wish (spec 123 decision 11).
  # The one test of that: the delete's refusal and the admin's words both ask it. Writes nothing; one query at each call,
  # through the membership's row and never the `membership` association, as {#household_collection} reads.
  #
  # @return [Boolean] false for a household with another member, with no household collection or with an empty one
  def household_collection_stranded_by_delete?
    household_collections.holding_something
      .where("(SELECT COUNT(*) FROM memberships others WHERE others.household_id = accounts.household_id) = 1").exists?
  end

  # Whether no one else is in this user's household, so that deleting them deletes the household too, when nothing keeps
  # it ({#household_collection_stranded_by_delete?}). What the admin's confirmation says (spec 131 decision 5). Writes
  # nothing; queries the database at each call.
  #
  # @return [Boolean]
  def only_member_of_household? = membership.household.memberships.one?

  # Ends what this user holds in +account+: removes their number-entry list, scanner sitting, stored upload and build
  # sittings, through their models, so the upload's file goes too, and ends what their sessions hold of it, the bulk selections and the chance
  # to undo a bulk removal or a Got it. A departure from a household does it to the household collection (spec 123
  # decisions 9 and 15), and so does a join to the collection joined, so that nothing left from before, or written by a
  # request that was running when they departed, comes back. Safe to call twice and inside a transaction; the file is
  # released when it commits.
  #
  # @param account [Account] the collection; no other member's rows, and nothing the collection holds, are touched
  # @return [void]
  def discard_working_state_in(account)
    discard_working_state(account_id: account.id)
    end_session_records_in(account)
  end

  private
    # Every account this user has working state in unless +scope+ narrows it: a cross-account read by the member's own id,
    # which is the one owner of the rows.
    def discard_working_state(**scope)
      [ NumberEntry, Scanner::Sitting, ImportUpload, Deck::BuildSitting ].each { |model| model.where(user_id: id, **scope).find_each(&:destroy!) }
    end

    # A session's records in one collection. A deleted user's go with their sessions, by the database.
    def end_session_records_in(account)
      held = { session_id: sessions.select(:id), account_id: account.id }
      BulkSelection.where(held).destroy_all
      BulkRemoval.where(held).undoable.find_each { it.update!(lots_data: nil) }
      Wish::Acquisition.where(held).usable.find_each(&:spend!)
    end

    # The one path from a user to a household's shared account: the user's membership, on the user's id (spec 123 FR-1).
    def household_collections
      Account.shared.joins("INNER JOIN memberships ON memberships.household_id = accounts.household_id").where(memberships: { user_id: id })
    end

    # A user is made with its account and its household of one, as the manager (spec 090 decision 8): one write, so a failed
    # save leaves none of the three.
    def build_account_and_household
      household = Household.of_one(name)
      build_account(household:)
      build_membership(household:, role: :manager)
    end

    def address_is_plainly_written
      return if errors.include?(:email_address) || Mailbox.plain?(email_address)

      errors.add(:email_address, User.address_message(email_address))
    end

    def account_is_personal
      errors.add(:account, "can't be a household collection") unless account.personal?
    end

    def membership_is_in_the_accounts_household
      return unless membership && account

      errors.add(:membership, "must be in the household of the account") unless membership.household == account.household
    end

    # A household can't lose its last manager by deleting the user while others are in it (spec 090 decision 7); the admin's
    # pages say why in their own words (spec 120 decision 14). Remembers the household for the delete's last step, from the
    # association, since a change of role moves no one between households; the role itself is read fresh by
    # {#members_stranded_by_delete}.
    def keep_a_manager_for_the_others
      @leaving_household = membership&.household
      return if members_stranded_by_delete.empty?

      errors.add(:base, "is the last manager of a household that has other members.")
      throw :abort
    end

    # A household collection that holds something is never thrown away, so its household's only member isn't deleted (spec
    # 123 decision 11, Q5): refused here, beside the only manager, so no path deletes the user and leaves a
    # household with no member.
    #
    # A refusal reads the household into the `membership` association before it aborts, as the manager's does: the admin's
    # words may name it after the transaction, when the user may be gone or in another one (#577).
    def keep_a_member_for_the_household_collection
      return unless household_collection_stranded_by_delete?

      membership&.household
      errors.add(:base, "is the only member of a household whose household collection isn't empty.")
      throw :abort
    end

    # The household of a user whose delete left no member goes with them, and its household collection first when that holds
    # nothing (spec 123 decision 11). `Household` refuses to go while it holds an account, so a collection with something
    # in it keeps both.
    def remove_an_empty_household
      return if @leaving_household.nil?

      # The deleted user's account went with them, so a household that stays counts again (spec 174 decision 6).
      Household::EntryCount.forget!(@leaving_household.id)
      return if @leaving_household.memberships.exists?

      shared = @leaving_household.shared_account
      shared.destroy! if shared && !shared.holds_something?
      @leaving_household.destroy
    end

    def keeps_an_admin
      errors.add(:admin, "can't be removed: Wyrm's Hoard needs at least one admin.") if User.admins.where.not(id:).none?
    end
end

# A named group of accounts (spec 090, ADR 0030). It starts as one user's, others come in by joining
# (`Household::Joining`, spec 120) and go by leaving or being removed (`Household::Leaving`, spec 122), and a manager of it
# renames it ({.rename_by}, spec 143). It stores the key of its plan (spec 162), read through {#plan} and {#limits}. It is
# the household's, not the collector's, so it is never scoped through `Current.account` and no request names one.
class Household < ApplicationRecord
  include DisplayName

  NAME_LIMIT = DisplayName::MAX_LENGTH
  # The sentences under the Rename field (spec 113 decision 8, spec 148).
  NAME_ERRORS = {
    blank: "Enter a name.",
    control: "A name can't contain control characters.",
    direction: "A name can't contain hidden text direction characters. Type it again rather than pasting.",
    too_long: "A name can be at most #{NAME_LIMIT} characters."
  }.freeze
  # The name of a household of one is the user's name followed by this: 12 characters, so the user's name is cut to 88.
  SUFFIX = "'s household".freeze

  has_many :memberships, dependent: nil # the foreign key has no action: a household that holds a member can't be deleted
  has_many :users, through: :memberships
  has_many :accounts, dependent: nil # likewise, so a delete can never reach an account and, through its cascades, a collection
  has_one :invitation, class_name: "Household::Invitation", dependent: :delete # a code goes with its household (spec 120)

  # Only when it changes: a stored key this version's registry lacks must not stop another change to the household
  # (spec 162 decision 7).
  validates :plan_key, inclusion: { in: Household::Plan::ALL.map(&:key) }, if: :plan_key_changed?

  before_destroy :refuse_while_held, prepend: true

  # The form of the name a household of one gets (spec 090 decision 2): the user's first 88 characters and "'s household",
  # at most 100. To build such a household use {.of_one}, which first leaves out of +user_name+ what no name is written with
  # (spec 148); this form stays as it was, since what follows repeats it in SQL.
  # `script/upgrade/households.rb` and the backfill migration build the same name in SQL with `substr`:
  # `spec/migrations/backfill_households_spec.rb` holds the backfill's SQL equal to this method, and
  # `spec/script/upgrade/households_spec.rb` builds its fixture names with it, against the check's SQL.
  #
  # @param user_name [String] the user's name
  # @return [String]
  def self.name_for(user_name) = "#{user_name.to_s.slice(0, NAME_LIMIT - SUFFIX.length)}#{SUFFIX}"

  # Renames the household +user+ manages (spec 143 decision 3), with the membership read in the transaction that writes
  # and past the query cache: a person who has stepped down, or joined another household, since the request began renames
  # nothing. Writes the name and `updated_at` of that one household, and nothing when the name is the one it had or is
  # refused. No caller names a household, so it is the one the user manages when this runs.
  #
  # @param user [User]
  # @param name [String] as typed
  # @return [Household, nil] nil, with nothing written, when the user manages no household; else their household, with the
  #   sentence on `errors[:name]` when the name is refused (`name_was` is still the stored one)
  # @raise [ActiveRecord::ActiveRecordError] when the write fails, with nothing changed
  def self.rename_by(user, name)
    ActiveRecord::Base.uncached do
      transaction do
        membership = Membership.find_by(user_id: user.id)
        next unless membership&.manager?

        membership.household.tap { it.update(name:) }
      end
    end
  end

  # Sets the plan of the household +user+ is in (spec 162 AC-1.6, AC-1.7), with the membership read in the transaction
  # that writes and past the query cache: a user who has left the household the page was drawn for changes neither one.
  # Writes the plan key and `updated_at` of that one household, and nothing when the key is the one it had or is refused.
  # No caller names a household: it is the one the user is in when this runs.
  #
  # @param user [User]
  # @param plan_key [Object] as sent; only a key of {Household::Plan::ALL} is taken, the stored one judged like any other
  # @param stamp [Object] as sent; must be the {#plan_stamp} of the user's household
  # @return [Household, nil] nil, with nothing written, when the user has no membership or the stamp is not that
  #   household's; else the household, with the sentence on `errors[:plan_key]` when the key is refused
  # @raise [ActiveRecord::ActiveRecordError] when the write fails, with nothing changed
  def self.set_plan_of(user, plan_key:, stamp:)
    ActiveRecord::Base.uncached do
      transaction do
        household = Membership.find_by(user_id: user.id)&.household
        next unless household && stamp.is_a?(String) && ActiveSupport::SecurityUtils.secure_compare(stamp, household.plan_stamp)

        if Household::Plan.find(plan_key)
          household.update(plan_key:)
        else
          household.errors.add(:plan_key, "Choose a plan.")
        end
        household
      end
    end
  end

  # The opaque text the plan page's form carries, as `household_stamp`, for the household it was drawn for (spec 162): a
  # form drawn for a household the user has since left matches no other. The same household always gives the same text,
  # and it shows no id. Its key is its own, so no crossing's stamp ({Household::Crossing.stamp}) passes for it. Reads
  # and writes nothing.
  #
  # @return [String] 64 hex digits
  def plan_stamp
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.key_generator.generate_key("household/plan"), id.to_s)
  end

  # The plan the household is on: its stored key, looked up in the registry. It asks the mode at each call (spec 162
  # decision 8), and makes no query on a loaded household.
  #
  # @return [Household::Plan, nil] nil with hosted mode off, where there are no plans, and for a key this version's
  #   registry lacks
  def plan
    Household::Plan.find(plan_key) if Hosted.on?
  end

  # The limits that apply to the household now: what anything that limits it asks. No query on a loaded household.
  #
  # @return [Household::Plan::Limits] {Household::Plan::UNLIMITED} whenever {#plan} is nil, so that an unknown key never
  #   refuses a household anything (spec 162 decision 7)
  def limits = plan&.limits || Household::Plan::UNLIMITED

  # Whether the household has as many members as its plan allows, or more, so that it takes no one (spec 174 FR-4). No
  # query where there is no member limit (hosted mode off, an unknown key), nor when the count of members is given; else
  # one count. A join asks it inside its write, past the query cache.
  #
  # @param members [Integer, nil] the household's members, when the caller has already read them
  # @return [Boolean]
  def full?(members = nil)
    limit = limits.members
    !limit.nil? && (members || memberships.count) >= limit
  end

  # The household collection: its account of kind shared (spec 123 decision 1). Read from the database at each call.
  #
  # @return [Account, nil] nil while the household has none
  def shared_account = Account.shared.find_by(household_id: id)

  # The household collection, made when the household has none: empty, with no user and the instance's default currency.
  # Call it inside the transaction of the write that needs it, so the account and that write commit together; it is safe
  # to call again. When it makes the account it also takes every member's sessions out of any household collection they
  # had chosen, so a choice only ever means the collection it was made for (spec 123 decision 2), whoever the maker is.
  #
  # @return [Account]
  # @raise [ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique] when it can't be made
  def ensure_shared_account!
    transaction { shared_account || make_shared_account! }
  end

  # A household of one for a user, not saved: the one place one is built, so that a new user's and the one a departure makes
  # are made alike (spec 090 decision 2, spec 122 decision 1). A name stored before the rule for names may hold what no name
  # is written with now; it is left out here, so that leaving a household is never refused for it (spec 148 decision 9).
  # Here and not in {.name_for}, which the released backfill and the upgrade check repeat in SQL.
  #
  # @param user_name [String] the user's name
  # @return [Household]
  def self.of_one(user_name) = new(name: name_for(DisplayName.writable(user_name)))

  # Puts a user and their account into this household, replacing the membership they have: the one place a membership is
  # replaced, for a join (`Household::Joining`) and a departure (`Household::Leaving`) alike. Writes the membership and the
  # account's household, and in hosted mode forgets both households' stored counts (spec 174 decision 6); the caller holds
  # the transaction and has decided that the move is allowed. The household left is not destroyed, and the user's
  # `membership` association holds the new row.
  #
  # @param user [User] a user with a membership and an account
  # @param role [Symbol] `:manager` or `:member`
  # @return [Household] the household left
  # @raise [ActiveRecord::ActiveRecordError] when a step fails
  def admit!(user, role:)
    membership = Membership.find_by!(user_id: user.id)
    left = membership.household
    membership.delete # without callbacks: a membership refuses to be destroyed on its own
    Membership.create!(household: self, user:, role:)
    user.account.reload.update!(household: self)
    EntryCount.forget!(left.id, id) # an account moved from one to the other
    left
  end

  private
    # One statement over the members' sessions, on purpose: the reset is of everyone's at once and runs no session callback.
    def make_shared_account!
      account = Account.create!(household: self, kind: :shared)
      Session.where(user_id: Membership.where(household_id: id).select(:user_id)).update_all(shared_collection: false)
      account
    end

    def refuse_while_held
      throw :abort if memberships.exists? || accounts.exists?
    end
end

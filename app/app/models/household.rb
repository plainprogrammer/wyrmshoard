# A named group of accounts (spec 090, ADR 0030). It starts as one user's, others come in by joining
# (`Household::Joining`, spec 120) and go by leaving or being removed (`Household::Leaving`, spec 122). It is the
# household's, not the collector's, so it is never scoped through `Current.account` and no request names one.
class Household < ApplicationRecord
  NAME_LIMIT = 100
  # The name of a household of one is the user's name followed by this: 12 characters, so the user's name is cut to 88.
  SUFFIX = "'s household".freeze

  has_many :memberships, dependent: nil # the foreign key has no action: a household that holds a member can't be deleted
  has_many :users, through: :memberships
  has_many :accounts, dependent: nil # likewise, so a delete can never reach an account and, through its cascades, a collection
  has_one :invitation, class_name: "Household::Invitation", dependent: :delete # a code goes with its household (spec 120)

  validates :name, presence: true, length: { maximum: NAME_LIMIT }

  before_destroy :refuse_while_held, prepend: true

  # The name a household of one gets (spec 090 decision 2): the user's first 88 characters and "'s household", at most 100.
  # `script/upgrade/households.rb` and the backfill migration build the same name in SQL with `substr`:
  # `spec/migrations/backfill_households_spec.rb` holds the backfill's SQL equal to this method, and
  # `spec/script/upgrade/households_spec.rb` builds its fixture names with it, against the check's SQL.
  #
  # @param user_name [String] the user's name
  # @return [String]
  def self.name_for(user_name) = "#{user_name.to_s.slice(0, NAME_LIMIT - SUFFIX.length)}#{SUFFIX}"

  # A household of one for a user, not saved: the one place one is built, so that a new user's and the one a departure makes
  # are made alike (spec 090 decision 2, spec 122 decision 1).
  #
  # @param user_name [String] the user's name
  # @return [Household]
  def self.of_one(user_name) = new(name: name_for(user_name))

  # Puts a user and their account into this household, replacing the membership they have: the one place a membership is
  # replaced, for a join (`Household::Joining`) and a departure (`Household::Leaving`) alike. Writes the membership and the
  # account's household, and nothing else; the caller holds the transaction and has decided that the move is allowed. The
  # household left is not destroyed, and the user's `membership` association holds the new row.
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
    left
  end

  private
    def refuse_while_held
      throw :abort if memberships.exists? || accounts.exists?
    end
end

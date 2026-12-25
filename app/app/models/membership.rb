# One user in one household, as a manager or a member (spec 090, ADR 0030). A household always has a manager: the model
# refuses to demote the last one and to remove a membership on its own; a membership goes with its user (`User` deletes it
# without these callbacks, and the database cascades). A membership is replaced in one place, `Household#admit!`, by a join
# (`Household::Joining`, spec 120 decision 9) and by a departure (`Household::Leaving`, spec 122 decision 1). A role is
# changed in one place, `Household::Roles` (spec 130 decision 1). The role check and the unique user are the database's too.
class Membership < ApplicationRecord
  belongs_to :household
  belongs_to :user

  enum :role, { manager: "manager", member: "member" }, validate: true

  validates :user_id, uniqueness: true, allow_nil: true
  validate :keeps_a_manager, on: :update, if: -> { role_changed?(from: "manager") }

  before_destroy { throw :abort }

  # Whether this is its household's only manager.
  #
  # @return [Boolean]
  def last_manager? = manager? && !household.memberships.manager.where.not(id:).exists?

  # Whether the holder of this membership may remove the holder of another from their household: only a manager removes,
  # and only a plain member of their own household, so neither themself nor another manager (spec 122 decision 3, ruling P1).
  # The one home of that rule: the removal and the household page ask it. It reads the two rows as loaded.
  #
  # @param other [Membership]
  # @return [Boolean]
  def may_remove?(other) = manager? && other.member? && other.household_id == household_id

  # Whether the holder of this membership may make the holder of another a manager: only a manager promotes, and only a
  # plain member of their own household (spec 130 decision 2). The one home of that rule: the promotion and the household
  # page ask it. It reads the two rows as loaded.
  #
  # @param other [Membership]
  # @return [Boolean]
  def may_promote?(other) = manager? && other.member? && other.household_id == household_id

  # Whether the holder of this membership may stop being a manager: they are one, and their household has another, so it
  # is never left without (spec 130 decision 3). The one home of that rule. It runs no query of its own: it judges the
  # rows it is given.
  #
  # @param memberships [Enumerable<Membership>] the memberships of the holder's household, the holder's own included or not
  # @return [Boolean]
  def may_step_down?(memberships) = manager? && memberships.any? { it.manager? && it.id != id }

  private
    def keeps_a_manager
      errors.add(:role, "can't change: a household needs a manager.") unless household.memberships.manager.where.not(id:).exists?
    end
end

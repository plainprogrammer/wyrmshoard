# The words about a household that are built from its records (spec 120 decisions 11, 12 and 14). Dates are UTC: the app
# keeps no time zone for a collector.
module HouseholdsHelper
  # How often a code works and until when (spec 120 decision 12, pending rulings P2 and P3).
  #
  # @param invitation [Household::Invitation]
  # @return [String]
  def invitation_expiry_sentence(invitation) = "Works once, until #{invitation.expires_at.utc.strftime("%-d %B %Y at %H:%M UTC")}."

  # Since when a member has been in the household: their membership's date, which tells two members with one name apart.
  #
  # @param membership [Membership]
  # @return [String]
  def member_joined_on(membership) = "joined #{membership.created_at.utc.strftime("%-d %B %Y")}"

  # Why an admin can't delete a household's only manager (spec 120 decision 14, pending ruling P7, which changes only
  # this). It names two of the others at most and counts the rest, so it stays short enough to carry to the next page.
  #
  # @param user [User] the manager
  # @param others [Array<User>] the other members, at least one, in the order to name them
  # @return [String]
  def stranded_household_sentence(user, others)
    "#{user.name} is the only manager of a household with #{member_names(others)}, and a household needs a manager."
  end

  private
    def member_names(members)
      first, second, *rest = members.map(&:name)
      return [ first, second ].compact.join(" and ") if rest.empty?

      "#{first}, #{second} and #{pluralize(rest.size, "other")}"
    end
end

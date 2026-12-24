# The words of the household page that hold a date (spec 120 decisions 11 and 12). Dates are UTC: the app keeps no time
# zone for a collector.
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
end

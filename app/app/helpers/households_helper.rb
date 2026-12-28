# The words about a household that are built from its records (spec 120 decisions 11, 12 and 14, spec 123 decisions 10
# and 11). Dates are UTC: the app keeps no time zone for a collector.
module HouseholdsHelper
  # What one of each thing a household collection holds is called, in the order the refusal lists them.
  HELD_NOUNS = { copies: "copy", decks: "deck", places: "place", wishes: "wish" }.freeze
  # How often a code works and until when (spec 120 decisions 2, 3, 12).
  #
  # @param invitation [Household::Invitation]
  # @return [String]
  def invitation_expiry_sentence(invitation) = "Works once, until #{invitation.expires_at.utc.strftime("%-d %B %Y at %H:%M UTC")}."

  # Why a full household offers no code and takes no one (spec 174 AC-4.1, AC-4.4).
  #
  # @param plan [Household::Plan] the household's, which has a member limit
  # @return [String]
  def full_household_sentence(plan)
    "The #{plan.name} plan allows #{counted(plan.limits.members, "member")}, so nobody can join. " \
      "Ask whoever runs this site for a larger plan."
  end

  # Since when a member has been in the household: their membership's date, which tells two members with one name apart.
  #
  # @param membership [Membership]
  # @return [String]
  def member_joined_on(membership) = "joined #{membership.created_at.utc.strftime("%-d %B %Y")}"

  # The stats line of the household page (spec 123 decision 10).
  #
  # @param members [Integer]
  # @param copies [Integer, nil] the household collection's copies, or nil for a household with no collection
  # @return [String]
  def household_stats_line(members, copies)
    line = pluralize(members, "member")
    copies ? "#{line} · #{counted(copies, "copy")} in the household collection" : line
  end

  # Why a join that would throw the household collection away is refused (spec 113 decision 8, spec 123 decision 11):
  # what it holds, naming only what there is.
  #
  # @param holdings [Hash{Symbol => Integer}] `Account#holdings`, with at least one of them above zero
  # @return [String]
  def holdings_sentence(holdings)
    held = HELD_NOUNS.filter_map { |key, noun| counted(holdings.fetch(key), noun) if holdings.fetch(key).positive? }
    "It still holds #{held.to_sentence(two_words_connector: " and ", last_word_connector: " and ")}. " \
      "Move or remove them before you join another household."
  end

  # What the leaver is told before they leave: they keep their collection, and how many copies are in it (spec 122
  # decision 5), and the household collection stays with the household (spec 123 decision 15, spec 113 decision 8). Each
  # count is left out at zero. Only the reader's own and the household's: no page states a figure from another's collection.
  #
  # @param copies [Integer] the reader's own copies
  # @param household_copies [Integer] the household collection's copies
  # @return [String]
  def leave_sentence(copies, household_copies)
    "You keep your own collection#{counted_aside(copies)}. " \
      "You will no longer see or change the household collection#{counted_aside(household_copies)}, which stays with the household."
  end

  # What a manager is told before they remove a member: the member keeps their collection, loses the household's, in which
  # nothing changes (spec 123 decision 15), and since when they were in, which tells two members with one name apart (spec
  # 122 decision 5). Nothing of the member's collection is stated.
  #
  # @param membership [Membership] the member's
  # @return [String]
  def removal_sentence(membership)
    name = membership.user.name
    "#{name} keeps their own collection. " \
      "#{name} will no longer see or change the household collection, and nothing in it changes. " \
      "#{name} #{member_joined_on(membership)}."
  end

  # What a leaver is also told when they have borrowed copies (spec 142 AC-6.1): the copies stay the household's, marked as
  # theirs.
  #
  # @param copies [Integer] the copies the reader has borrowed
  # @return [String, nil] nil for none
  def borrowed_on_leave_sentence(copies)
    return if copies.zero?

    "You've borrowed #{counted(copies, "copy")} from the household collection. " \
      "#{copies == 1 ? "It stays" : "They stay"} marked as borrowed by you until someone marks #{them(copies)} returned."
  end

  # What a manager is also told before they remove a member who has borrowed copies (spec 142 AC-6.1): a figure of the
  # household collection, and nothing of the member's own.
  #
  # @param name [String] the member's
  # @param copies [Integer] the copies they have borrowed
  # @return [String, nil] nil for none
  def borrowed_on_removal_sentence(name, copies)
    return if copies.zero?

    "#{name} has borrowed #{counted(copies, "copy")}. " \
      "#{copies == 1 ? "It stays" : "They stay"} marked as borrowed until someone marks #{them(copies)} returned."
  end

  # A household's plan by name, for the admin users page (spec 162 AC-1.1, AC-1.13). No query on a loaded household.
  #
  # @param household [Household]
  # @return [String] "Unknown" when the household is on no plan, which on a hosted page means a key the registry lacks
  def plan_name(household) = household.plan&.name || "Unknown"

  # What a plan allows, for the plan page's choices (spec 162 AC-1.3): the member limit and the entry limit, and no
  # price or AI quota.
  #
  # @param limits [Household::Plan::Limits] of a plan of the registry
  # @return [String]
  def plan_limits_sentence(limits)
    members = limits.members == 1 ? "1 member" : "up to #{counted(limits.members, "member")}"
    entries = limits.entries ? "#{number_with_delimiter(limits.entries)} different catalog entries" : "unlimited catalog entries"
    "#{members}, #{entries}"
  end

  # What a manager is told before they make a member a manager (spec 130 decision 4, ruling P2): what a manager can do,
  # that the reader can't take the role back, and since when the member was in, which tells two members with one name apart.
  #
  # @param membership [Membership] the member's
  # @return [String]
  def promotion_sentence(membership)
    name = membership.user.name
    "A manager can create invitation codes, remove members, make other members managers and rename the household. " \
      "You stay a manager, and only #{name} can give up the role. #{name} #{member_joined_on(membership)}."
  end

  # What a removed member is told, once (spec 122 decision 7).
  #
  # @param name [String] the name of the household they were removed from
  # @return [String]
  def removed_from_household_sentence(name) = "You're no longer in #{name}."

  # Why an admin can't delete a household's only manager (spec 120 decision 14; the maintainer's ruling of 2026-12-24). It names two of the others at most and counts the rest, so it stays short enough to carry to the next page.
  #
  # @param user [User] the manager
  # @param others [Array<User>] the other members, at least one, in the order to name them
  # @return [String]
  def stranded_household_sentence(user, others)
    "#{user.name} is the only manager of a household with #{member_names(others)}, and a household needs a manager."
  end

  # Why an admin can't delete the only member of a household whose household collection holds something (spec 123
  # decision 11).
  #
  # @param user [User] the member
  # @return [String]
  def stranded_collection_sentence(user)
    "#{user.name} is the only member of a household whose household collection isn't empty."
  end

  # What an admin is told when a refused delete can no longer say why, because the household changed in between (#577).
  # It names the household by its stored name, the one that refused: the user's refusal has read it into `membership`.
  #
  # @param user [User] a user whose delete the model has just refused
  # @return [String]
  def changed_household_sentence(user)
    "#{user.membership.household.name} changed just now, so nothing was deleted. Try again."
  end

  # What deleting a household's only member does to the household (spec 131 decision 5). It names the household by its
  # stored name, which need not be the user's.
  #
  # @param user [User] an only member
  # @return [String]
  def only_member_sentence(user)
    "#{user.name} is the only member of #{user.membership.household.name}, so the household is deleted too."
  end

  # A household's members by name, every one, for the admin users page (spec 131 decision 3): "Ada", "Ada and Sam",
  # "Ada, Sam and Noor".
  #
  # @param members [Array<User>] in the order to name them
  # @return [String]
  def members_list(members)
    members.map(&:name).to_sentence(two_words_connector: " and ", last_word_connector: " and ")
  end

  private
    def counted(number, noun) = pluralize(number_with_delimiter(number), noun)

    def them(number) = number == 1 ? "it" : "them"

    # ", 1,204 copies" after the name of a collection, or nothing for an empty one.
    def counted_aside(copies) = (", #{counted(copies, "copy")}" if copies.positive?)

    def member_names(members)
      first, second, *rest = members.map(&:name)
      return [ first, second ].compact.join(" and ") if rest.empty?

      "#{first}, #{second} and #{pluralize(rest.size, "other")}"
    end
end

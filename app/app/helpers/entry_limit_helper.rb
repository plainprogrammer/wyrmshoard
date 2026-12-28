# The sentences said of a plan's printing limit (spec 174 Stories 1 to 3): the banner of a household past it, and what is
# said when it refuses something. Each names a household's count and the plan's ceiling. It speaks of "you" while
# households don't show for the member, and of "the household" while they do (decision 14). None offers anything for sale
# or names a price or a paid plan (decision 2).
#
# @see file:tenancy-and-accounts.md
module EntryLimitHelper
  # The two ways out that a refusal names (spec 174 decision 2).
  REMEDY = "Remove some, or ask whoever runs this site for a larger plan.".freeze

  # What the layout's banner says of a household past its plan's limit (AC-1.1, AC-1.2), from its stored count. Nil with
  # hosted mode off, which is asked first and then nothing is read; on a page of no collection or a focused one (decision
  # 4); and for a household at or under its limit or with none. At most `Household::EntryCount.standing`'s queries, which
  # read no lot while a count is stored; when nothing is stored it counts and stores.
  #
  # @return [String, nil]
  def entry_limit_notice
    return unless Hosted.on?
    return unless collection_page? && !content_for?(:focused)

    standing = Household::EntryCount.standing(Current.account.household_id)
    entry_limit_banner(standing) if standing && standing.count > standing.limits.entries
  end

  # What a refusal of one add says (AC-2.1 to AC-2.6).
  #
  # @param reached [Household::EntryLimit::Reached] whose count is what the household holds now
  # @return [String]
  def entry_limit_refusal(reached)
    "Nothing was added. #{entry_limit_figure(reached, "You have", "The household has")} #{REMEDY}"
  end

  # What an import that can't be applied for the plan says (AC-2.9, AC-2.10).
  #
  # @param reached [Household::EntryLimit::Reached] whose count is what the household would hold afterwards
  # @return [String]
  def entry_limit_import_refusal(reached)
    "This file can't be applied: #{entry_limit_figure(reached, "you would have", "the household would have")} #{REMEDY}"
  end

  # What a refused Undo of a bulk removal says (AC-3.8).
  #
  # @param reached [Household::EntryLimit::Reached] whose count is what the household would hold afterwards
  # @return [String]
  def entry_limit_undo_refusal(reached)
    "Nothing restored. #{entry_limit_figure(reached, "You would have", "The household would have")}"
  end

  private
    def entry_limit_banner(standing)
      limits = standing.limits
      includes = "#{Current.households_show? ? "The household has" : "You have"} " \
        "#{number_with_delimiter(standing.count)} different printings. " \
        "The #{standing.plan_name} plan includes #{number_with_delimiter(limits.entries)}"
      return "#{includes} and takes no new one past #{number_with_delimiter(limits.ceiling)}. #{REMEDY}" if standing.count < limits.ceiling

      "#{includes}, so no new printing can be added. " \
        "Everything already here can still be viewed, edited, moved and exported. #{REMEDY}"
    end

    def entry_limit_figure(reached, yours, households)
      "#{Current.households_show? ? households : yours} #{number_with_delimiter(reached.count)} different printings, " \
        "and the #{reached.plan_name} plan takes no new one past #{number_with_delimiter(reached.limits.ceiling)}."
    end
end

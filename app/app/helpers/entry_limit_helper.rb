# The sentences said when a plan's printing limit refuses something (spec 174 Stories 2 and 3). Each names the figure the
# refusal carries and the plan's ceiling, of "you" while households don't show for the member and of "the household" while
# they do (decision 14). None offers anything for sale or names a price or a paid plan (decision 2).
#
# @see file:tenancy-and-accounts.md
module EntryLimitHelper
  # The two ways out that a refusal names (spec 174 decision 2).
  REMEDY = "Remove some, or ask whoever runs this site for a larger plan.".freeze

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
    def entry_limit_figure(reached, yours, households)
      "#{Current.households_show? ? households : yours} #{number_with_delimiter(reached.count)} different printings, " \
        "and the #{reached.plan_name} plan takes no new one past #{number_with_delimiter(reached.limits.ceiling)}."
    end
end

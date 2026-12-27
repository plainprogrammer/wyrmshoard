# A record of working state, a number-entry list, a scanner sitting or a stored import upload, which is one member's own
# in one collection: one per account and member, so that members of a household don't share a list, redirect each other's
# adds or replace each other's preview (spec 123 decision 9, Q6). The database leaves the column nullable and
# restricts the user's delete; the member is required here. A build sitting (spec 173) is one per account, member and
# deck. A caller that names none gets the account's own user, which a household collection doesn't have, so there such
# a caller fails loudly.
#
# @see file:collection-and-lots.md
module MemberWorkingState
  extend ActiveSupport::Concern

  included do
    belongs_to :user
    before_validation -> { self.user ||= account&.user }, on: :create
  end
end

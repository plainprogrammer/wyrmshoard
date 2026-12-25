# What a form carries when some of its choices write across the member's own collection and their household's (spec 142
# FR-1), as the pages of spec 139's moves carry it. A page that only ever crosses uses `CrossesCollections` instead.
module CrossingFieldsHelper
  # The hidden `direction=shared` and `household_stamp` of a form of the own collection while households show: what
  # `Household::Crossing.write` judges the write by. The drawn-for `kind` is added by the form helpers. One query besides
  # `Current.households_show?`'s.
  #
  # @return [ActiveSupport::SafeBuffer, nil] nil in the household collection and while households don't show
  def crossing_fields
    return if Current.account.shared? || !Current.households_show?

    household = Current.user.household_collection
    return unless household # removed from the household while this request ran

    safe_join([ hidden_field_tag(:direction, "shared", id: nil), hidden_field_tag(:household_stamp, Household::Crossing.stamp(household), id: nil) ])
  end
end

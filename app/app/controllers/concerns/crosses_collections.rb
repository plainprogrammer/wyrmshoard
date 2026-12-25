# What a controller of a move out of the working collection into the other one of the member's pair needs (spec 139 FR-1,
# decision 2): the source is the working collection, so the destination is the other. Its pages and writes are 404 unless
# households show, and a write whose `direction` is not {#other_kind} is a 404. It answers
# {Household::Crossing::Refused} with the reload alert. A controller that includes it reads no record of its own before
# the crossing on a write, so a refusal comes before any 404 of a record.
#
# A view gets {#other_kind}, {#other_collection} and {#household_stamp}: the page's `direction`, its picker and currency,
# and the household it was drawn in. The other collection is read to draw a page, never to write: a write takes it from
# {Household::Crossing.write}.
#
# @see file:tenancy-and-accounts.md
module CrossesCollections
  extend ActiveSupport::Concern

  included do
    before_action :refuse_what_cannot_cross
    helper_method :other_kind, :other_collection, :household_stamp
    rescue_from Household::Crossing::Refused, with: :refuse_crossing
  end

  private
    def refuse_what_cannot_cross
      raise ActiveRecord::RecordNotFound unless Current.households_show?
      return if request.get? || request.head?

      raise ActiveRecord::RecordNotFound unless params[:direction] == other_kind
    end

    # The destination's kind, `"personal"` or `"shared"`.
    def other_kind = Current.account.shared? ? "personal" : "shared"

    # A 404 when there is none: a member removed while the request runs has no household collection any more.
    def other_collection
      @other_collection ||= (Current.account.shared? ? Current.user.account : Current.user.household_collection) ||
        raise(ActiveRecord::RecordNotFound)
    end

    # What the page's form carries as `household_stamp` (spec 139 decision 4).
    def household_stamp = Household::Crossing.stamp(Current.account.shared? ? Current.account : other_collection)

    # Lands by the request's own address, whatever page the browser says it came from: the card's page when the card is
    # found through the working collection, else the collection. A controller may override it.
    def refuse_crossing
      redirect_to collection_landing(request.fullpath, account: Current.account), status: :see_other, alert: DrawnForCollection::RELOAD
    end
end

# The switch between a user's own collection and the household's (spec 123 decision 5). Its page posts a kind, never an
# account, with the address it was on; the household page's refusal to join posts here too, with no address.
#
# A kind that is none, or the household's while households don't show, changes nothing. Any other press lands the collector
# by spec 113's table (`CollectionLanding`) and ends the session's bulk selection.
#
# @see file:tenancy-and-accounts.md
class WorkingCollectionsController < ApplicationController
  acts_on_no_collection # its kind is where the switch goes, not what a page was drawn for (spec 123 decision 7)

  def create
    # Read before the choice changes: the records and the selection the address stands for are the collection being left's.
    landing = collection_landing(params[:return_to].to_s, account: Current.account)
    switch_to(params[:kind]) if Account.kinds.value?(params[:kind]) && (params[:kind] == "personal" || Current.households_show?)
    redirect_to landing, status: :see_other
  end

  private
    # The choice is the session's, a yes or no and never an account (spec 123 decision 2). "My collection" pressed by a
    # session already in its own collection writes none: one that a departure left there, on a page drawn before it, is
    # still owed the sentence saying so (spec 123 decision 15), which only a page, a join or a new household collection
    # may take.
    def switch_to(kind)
      Current.session.update!(shared_collection: kind == "shared") unless kind == "personal" && Current.account.personal?
      BulkSelection.where(session: Current.session).destroy_all
      Current.reset_collection
    end
end

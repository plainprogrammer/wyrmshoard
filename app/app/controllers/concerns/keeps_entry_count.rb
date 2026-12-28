# The stored count after a write (spec 174 decision 6): after every request of a signed-in user's page of a collection
# that isn't a GET or a HEAD, their household's count is brought up to date. `ApplicationController` includes it, so a new
# way of adding or removing is covered with no further work; a controller that says `acts_on_no_collection` is left out,
# and the writes there that move an account forget the count themselves.
#
# With hosted mode off it asks nothing of the database.
#
# @see file:tenancy-and-accounts.md
module KeepsEntryCount
  extend ActiveSupport::Concern

  included do
    after_action :keep_entry_count
  end

  private
    def keep_entry_count
      return if request.get? || request.head?
      return unless Hosted.on? && acts_on_collection? && Current.session && Current.account

      # Found by the account's id as the count is read: the one loaded with the session predates a join or a departure that
      # committed during the request.
      Household::EntryCount.refresh!(Account.where(id: Current.account.id).select(:household_id))
    end
end

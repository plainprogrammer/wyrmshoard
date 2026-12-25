# Telling a removed member, once (spec 122 decision 7): what the layout asks to draw the alert in the status line. The
# alert is used up only by a page the person is shown, so a request that draws none leaves it owed: a `HEAD`, a Turbo
# frame's, a form's answer and, above all, a prefetch, whose page Turbo shows on a click without asking again. The
# scanner and a redirect draw no status line, so they never ask. It reads only the signed-in user, which every request has
# loaded, and names no household table.
module HouseholdRemovalNotice
  extend ActiveSupport::Concern

  included do
    helper_method :household_removal_alert, :household_removal_withheld?
  end

  private
    # The name of the household to say the person was removed from, claimed by asking (see `User#claim_household_removal`),
    # so only the layout's status line may ask. Once a request: a second asking answers as the first did.
    def household_removal_alert
      return @household_removal_alert if defined?(@household_removal_alert)

      @household_removal_alert = (Current.user.claim_household_removal if Current.user && page_shown_to_the_person?)
    end

    # Whether this is a prefetched page of a person who is owed the alert, which must turn link prefetch off so that their
    # next click asks the server.
    def household_removal_withheld? = prefetch? && Current.user&.removed_from_household.present?

    def page_shown_to_the_person? = request.get? && !request.head? && !prefetch? && !turbo_frame_request?
end

# Telling a person, once on each session that was working in the household collection and no longer can, that it is in
# their own (spec 123 decision 15; spec 122 O1): what the layout asks to draw the sentence in the status line, and what the
# leaver's own line uses. It is said and used up by the rules of the removed member's alert (spec 122 decision 7,
# `HouseholdRemovalNotice`), but by session, not by person, so the two can stand together or alone.
module WorkingCollectionNotice
  extend ActiveSupport::Concern

  SENTENCE = "You're now in your collection.".freeze

  included do
    helper_method :working_collection_notice, :working_collection_notice_withheld?
  end

  private
    # The sentence, when this page is the one to say it, claimed by asking (see `Session#claim_departure_notice`), so only
    # the layout's status line may ask. Once a request: a second asking answers as the first did.
    #
    # @return [String, nil]
    def working_collection_notice
      return @working_collection_notice if defined?(@working_collection_notice)

      @working_collection_notice = (claim_working_collection_notice if page_shown_to_the_person?)
    end

    # The sentence, claimed now whatever the request is: for a line that says it itself, such as the leaver's.
    def claim_working_collection_notice
      SENTENCE if Current.session&.claim_departure_notice(Current.account)
    end

    # Whether this is a prefetched page of a session owed the sentence, which must turn link prefetch off so that the next
    # click asks the server.
    def working_collection_notice_withheld? = prefetch? && !!Current.session&.left_household_collection?(Current.account)
end

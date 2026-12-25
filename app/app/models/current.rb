# What a request knows of who is asking: the session, and what is read from it once a request. {#account} is the one
# place the working collection is resolved (spec 123 FR-1, ADR 0036): no request, cookie or session field names an
# account, and code that means the user's own collection says `Current.user.account`.
#
# Both readings are memoised in attributes, never in instance variables, which would outlive the reset between requests.
# Assigning the session clears them; a write that changes the session's choice or the user's membership within a request
# calls {.reset_collection}.
class Current < ActiveSupport::CurrentAttributes
  attribute :session
  attribute :account_memo, :households_show_memo
  delegate :user, to: :session, allow_nil: true

  # Sets the request's session and forgets what was read through the last one, so a sign-in within a request is answered
  # for the new session.
  #
  # @param session [Session, nil]
  def session=(session)
    reset_collection
    super
  end

  # The working collection: the household collection when the session says so and the user's household has one now, else
  # the user's own (spec 123 decision 2). One query the first time in a household collection session, none in any other.
  #
  # @return [Account, nil] nil for a visitor
  def account
    self.account_memo ||= session&.working_account
  end

  # Whether households show, so that a page tells the two collections apart (spec 123 decision 4): the household has a
  # household collection and two or more members or something in it, or the session works in it. At most one query
  # besides {#account}'s, the first time.
  #
  # @return [Boolean] false for a visitor, at no query
  def households_show?
    self.households_show_memo = account.present? && (account.shared? || user.household_collection_shows?) if households_show_memo.nil?
    households_show_memo
  end

  # Forgets the two readings, so the next one asks again.
  #
  # @return [void]
  def reset_collection
    self.account_memo = nil
    self.households_show_memo = nil
  end
end

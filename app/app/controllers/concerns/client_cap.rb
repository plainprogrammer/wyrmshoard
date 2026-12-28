# The cap on what one client submits, on signing in and on signing up, each controller counted apart. Every `create`
# that reaches it counts, whatever its answer, and past the cap the request is refused before the action runs, so before
# any password work. Counts are kept where the sign-in limit's are and reset the same way.
#
# The including controller defines `refuse_over_cap`, the 429 in its own page, which makes no password digest. Include
# it after the gates, so that a request refused by one of those never counts, and before any narrower limit, so that a
# request the narrower one refuses counts here too.
#
# @see file:tenancy-and-accounts.md
module ClientCap
  extend ActiveSupport::Concern
  include ClientKey

  # Submissions one client gets within the window: room for the people behind one router.
  CLIENT_CAP = 60
  # The window the cap is of, as long as the other sign-in limits'.
  WINDOW = 3.minutes

  included do
    rate_limit to: CLIENT_CAP, within: WINDOW, only: :create, name: "client_cap",
      by: -> { client_key }, with: -> { refuse_over_cap },
      store: Rails.application.config.x.sign_in_rate_limit_store || Rails.cache
  end
end

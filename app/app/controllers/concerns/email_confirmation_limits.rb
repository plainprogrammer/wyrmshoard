# The limits of confirming an address (spec 175 decisions 8 and 9), on signing up, on "Send again" and on confirming,
# kept where the sign-in limit's are and reset the same way. A controller includes it and declares the ones it takes.
# Each set is checked in the order client, instance, address, and a limit that refuses halts the request, so it counts
# nothing against a later one. Declare them after the gates, so that a request refused by one of those never counts.
# Sign-up and "Send again" are counted apart but for the address's two limits, which count the messages asked for one
# address by either.
#
# The including controller defines `submitted_address` (the address the request sent, a String), `refuse_sign_up`,
# `refuse_resend` and `refuse_confirmation` (the 429 in its own page, for the limits it declares) and `answer_as_sent`
# (what an accepted asking answers), which is also the answer over an address's limit, since an answer of its own would
# say that somebody asked for the address lately.
#
# @see file:tenancy-and-accounts.md
module EmailConfirmationLimits
  extend ActiveSupport::Concern
  include ClientKey
  include KeyedDigest

  # Sign-ups one client gets in an hour.
  SIGN_UP_CLIENT_HOURLY = 10
  # Sign-ups one client gets in 24 hours.
  SIGN_UP_CLIENT_DAILY = 20
  # Sign-ups the whole instance takes in an hour, which bounds the waiting accounts however many clients ask.
  SIGN_UP_INSTANCE_HOURLY = 200
  # "Send again" one client gets in 3 minutes, as sign-in gives attempts.
  RESEND_CLIENT_BURST = 10
  # "Send again" one client gets in an hour, so that one client can't use up the instance's.
  RESEND_CLIENT_HOURLY = 20
  # "Send again" the whole instance takes in an hour, which bounds the mail and the queue.
  RESEND_INSTANCE_HOURLY = 200
  # Messages one address can be asked in 15 minutes, by sign-up and "Send again" together.
  ADDRESS_BURST = 3
  # Messages one address can be asked in 24 hours, by sign-up and "Send again" together.
  ADDRESS_DAILY = 10
  # Submissions of the confirm page with one token that one client gets in 3 minutes.
  CONFIRM_BURST = 10

  class_methods do
    # Declares the limits on signing up: the client's two, the instance's and the address's two.
    #
    # @param options [Hash] a `before_action`'s `only:` and `if:`, naming the requests that count
    # @return [void]
    def limit_sign_ups(**options)
      refusal = -> { refuse_sign_up }
      client = -> { client_key }
      limit_to "sign_up_client_hourly", SIGN_UP_CLIENT_HOURLY, 1.hour, by: client, with: refusal, **options
      limit_to "sign_up_client_daily", SIGN_UP_CLIENT_DAILY, 24.hours, by: client, with: refusal, **options
      limit_to "sign_up_instance", SIGN_UP_INSTANCE_HOURLY, 1.hour, by: -> { "all" }, with: refusal, **options
      limit_addresses(**options)
    end

    # Declares the limits on "Send again": the client's two, the instance's and the address's two.
    #
    # @param options [Hash] a `before_action`'s `only:` and `if:`, naming the requests that count
    # @return [void]
    def limit_resends(**options)
      refusal = -> { refuse_resend }
      client = -> { client_key }
      limit_to "resend_client_burst", RESEND_CLIENT_BURST, 3.minutes, by: client, with: refusal, **options
      limit_to "resend_client_hourly", RESEND_CLIENT_HOURLY, 1.hour, by: client, with: refusal, **options
      limit_to "resend_instance", RESEND_INSTANCE_HOURLY, 1.hour, by: -> { "all" }, with: refusal, **options
      limit_addresses(**options)
    end

    # Declares the limit on confirming, by client and submitted token, so that people behind one address can't block
    # each other's last step. The token is read from `params[:token]`.
    #
    # @param options [Hash] a `before_action`'s `only:` and `if:`, naming the requests that count
    # @return [void]
    def limit_confirmations(**options)
      limit_to "confirm_burst", CONFIRM_BURST, 3.minutes,
        by: -> { "#{client_key} #{confirmation_token_key}" }, with: -> { refuse_confirmation }, **options
    end

    private
      # One scope for every controller that declares them, so an address's messages are counted together.
      def limit_addresses(**options)
        key = -> { confirmation_address_key }
        answer = -> { answer_as_sent }
        shared = { scope: "email_confirmation_address", by: key, with: answer }
        limit_to "burst", ADDRESS_BURST, 15.minutes, **shared, **options
        limit_to "daily", ADDRESS_DAILY, 24.hours, **shared, **options
      end

      def limit_to(name, to, within, **options)
        rate_limit to:, within:, name:, store: Rails.application.config.x.sign_in_rate_limit_store || Rails.cache, **options
      end
  end

  private
    # What an address's limits are counted under: a keyed digest of the address as the app would store it, without a
    # plus tag, so the cache holds no address. Nothing is looked up, so it is the same work whether or not the address
    # has an account.
    def confirmation_address_key
      address = User.normalize_value_for(:email_address, submitted_address)
      # The tag runs from the local part's first "+" that doesn't start it (spec 175 decision 9).
      keyed_digest("email confirmation address limit", address.sub(/\A([^@][^@+]*)\+[^@]*(?=@)/, '\1'))
    end

    # What a submitted token is counted under: a keyed digest of it as tidied, so a pasted link counts as its token.
    def confirmation_token_key
      keyed_digest("email confirmation attempt limit", EmailConfirmation.token_in(params[:token]))
    end
end

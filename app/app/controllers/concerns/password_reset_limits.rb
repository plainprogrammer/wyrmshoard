require "ipaddr"

# The limits on asking for a password reset (spec 126 decision 6), kept where the sign-in limit's are and reset the same
# way. They are checked in the order they are declared, and one that refuses halts the request, so it counts nothing
# against a later one. Include it after the gates, so that a request refused by one of those never counts either.
#
# The including controller defines `refuse_reset_request` (the 429 for a client's and the instance's limits) and
# `answer_as_sent` (what an accepted request answers), which is also the answer over an address's limit: an answer of
# its own would say that somebody asked for the address lately.
#
# @see file:tenancy-and-accounts.md
module PasswordResetLimits
  extend ActiveSupport::Concern

  # Askings one client gets in 3 minutes, as sign-in gives attempts.
  CLIENT_BURST = 10
  # Askings one client gets in an hour, so that one client can't use up the instance's (ruling P4).
  CLIENT_HOURLY = 20
  # Askings the whole instance takes in an hour, which bounds the mail and the queue however many clients ask (ruling P4).
  INSTANCE_HOURLY = 500
  # Messages one address can be sent in 15 minutes, however many clients ask.
  ADDRESS_BURST = 3
  # Messages one address can be sent in 24 hours.
  ADDRESS_DAILY = 10
  # Submissions of a new password with one token that one client gets in 3 minutes.
  CHANGE_BURST = 10

  included do
    store = Rails.application.config.x.sign_in_rate_limit_store || Rails.cache
    # Every limit names its action, so no GET counts.
    rate_limit to: CLIENT_BURST, within: 3.minutes, only: :create, name: "client_burst",
      by: -> { reset_client }, with: -> { refuse_reset_request }, store: store
    rate_limit to: CLIENT_HOURLY, within: 1.hour, only: :create, name: "client_hourly",
      by: -> { reset_client }, with: -> { refuse_reset_request }, store: store
    rate_limit to: INSTANCE_HOURLY, within: 1.hour, only: :create, name: "instance",
      by: -> { "all" }, with: -> { refuse_reset_request }, store: store
    rate_limit to: ADDRESS_BURST, within: 15.minutes, only: :create, name: "address_burst",
      by: -> { reset_address_key }, with: -> { answer_as_sent }, store: store
    rate_limit to: ADDRESS_DAILY, within: 24.hours, only: :create, name: "address_daily",
      by: -> { reset_address_key }, with: -> { answer_as_sent }, store: store
  end

  private
    # Who a client limit counts: its address, an IPv6 one as its /64, since one network holds that many addresses. An
    # IPv4 address written as IPv6 is turned into the IPv4 one first: masked as it stands, every such visitor would be
    # one client. `remote_ip` can be "" or no address at all, which counts as it is.
    def reset_client
      address = IPAddr.new(request.remote_ip.to_s).native
      address = address.mask(64) if address.ipv6?
      address.to_s
    rescue IPAddr::Error
      request.remote_ip.to_s
    end

    # What an address's limits are counted under: a keyed digest of the address as the app would store it, so the cache
    # holds no address. Nothing is looked up, so it is the same work whether or not the address has an account.
    def reset_address_key
      key = Rails.application.key_generator.generate_key("password reset address limit", 32)
      OpenSSL::HMAC.hexdigest("SHA256", key, User.normalize_value_for(:email_address, submitted_address))
    end

    # The address the request sent. A parameter that isn't a string is blank (spec 126 FR-1): handed to the lookup, a
    # list of addresses would find a user.
    def submitted_address = params[:email_address].is_a?(String) ? params[:email_address] : ""
end

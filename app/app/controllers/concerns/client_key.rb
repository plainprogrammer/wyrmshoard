require "ipaddr"

# Who a limit per client counts, so that password reset, sign-in and sign-up count the same people as one client. A
# controller includes it and calls `client_key` from a limit's `by:`.
#
# @see file:tenancy-and-accounts.md
module ClientKey
  private
    # The client's address, an IPv6 one as its /64, since one network holds that many addresses. An IPv4 address written
    # as IPv6 is turned into the IPv4 one first: masked as it stands, every such visitor would be one client. `remote_ip`
    # can be "" or no address at all, which counts as it is.
    #
    # @return [String]
    def client_key
      address = IPAddr.new(request.remote_ip.to_s).native
      address = address.mask(64) if address.ipv6?
      address.to_s
    rescue IPAddr::Error
      request.remote_ip.to_s
    end
end

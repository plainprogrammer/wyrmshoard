# What a limit counts something secret or personal under, such as an address or a token, so that the cache, which is a
# database, holds neither. A controller's limits concern includes it and calls `keyed_digest` from a limit's `by:`.
#
# @see file:tenancy-and-accounts.md
module KeyedDigest
  private
    # An HMAC-SHA256 of the value under a key derived from the app's secret for that purpose alone, so one value counted
    # under two purposes gives two keys that don't match. It looks nothing up and writes nothing.
    #
    # @param purpose [String] what is counted; changing it starts the counts already in the cache again
    # @param value [String]
    # @return [String] 64 hex characters
    def keyed_digest(purpose, value)
      OpenSSL::HMAC.hexdigest("SHA256", Rails.application.key_generator.generate_key(purpose, 32), value)
    end
end

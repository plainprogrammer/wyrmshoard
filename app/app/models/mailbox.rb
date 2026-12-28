require "mail" # or {.one?}'s rescue would turn a library not yet loaded into a refusal of every address

# What the mail library, which delivery uses, reads an address as, as `WyrmsHoard::MailSettings` checks the sender: a
# stored value that reads as two mailboxes or a group would send one user's link elsewhere, so the delivery jobs send
# nothing to it (spec 126 decision 9, spec 175). {.plain?} asks more, of an address as it is taken.
module Mailbox
  # Whether an address is exactly one mailbox with a local part and a domain, so that mail to it goes to one place.
  #
  # @param address [Object]
  # @return [Boolean]
  def self.one?(address)
    list = Mail::AddressList.new(address.to_s)
    mailbox = list.addresses.first
    list.addresses.one? && list.group_names.empty? && !mailbox.local.to_s.empty? && !mailbox.domain.to_s.empty?
  rescue StandardError
    false # the parser's errors quote what they were given
  end

  # Whether an address is written plainly, so that what is stored is the mailbox mail goes to: one mailbox, which is the
  # whole of the string, with no quote or backslash, in ASCII characters only (spec 175 decision 16). The mail library
  # rewrites the others inside the address, so a message would go elsewhere or nowhere; an international domain is
  # written in its `xn--` form. Asked when an address is made or changed, never of a stored one, so an account that
  # exists keeps working.
  #
  # @param address [Object]
  # @return [Boolean]
  def self.plain?(address)
    string = address.to_s
    string.ascii_only? && one?(string) && !string.match?(/["\\]/) &&
      Mail::AddressList.new(string).addresses.first.address == string
  end
end

# What the mail library, which delivery uses, reads an address as, as `WyrmsHoard::MailSettings` checks the sender: a
# stored value that reads as two mailboxes or a group would send one user's link elsewhere, so the delivery jobs send
# nothing to it (spec 126 decision 9, spec 175).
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
end

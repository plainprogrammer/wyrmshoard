require "rails_helper"
require "net/smtp"

RSpec.describe PasswordReset::DeliveryFailed, type: :model do
  def reply(line) = Net::SMTP::Response.parse(line)

  describe ".for" do
    it "defers a passing reason", :aggregate_failures do
      [ Net::OpenTimeout.new, Net::ReadTimeout.new, Errno::ECONNREFUSED.new, Errno::ECONNRESET.new,
        Errno::EHOSTUNREACH.new, Errno::ENETUNREACH.new, SocketError.new, EOFError.new,
        Net::SMTPServerBusy.new(reply("451 4.3.0 try later")) ].each do |error|
        expect(described_class.for(error)).to be_an_instance_of(PasswordReset::DeliveryDeferred), error.class.name
      end
    end

    it "fails any other reason at once", :aggregate_failures do
      [ Net::SMTPAuthenticationError.new(reply("535 5.7.8 bad credentials")), OpenSSL::SSL::SSLError.new, ArgumentError.new,
        Net::SMTPFatalError.new(reply("550 5.1.1 no such user")) ].each do |error|
        expect(described_class.for(error)).to be_an_instance_of(described_class), error.class.name
      end
    end

    it "names the class and the server's status, and nothing the error said", :aggregate_failures do
      error = described_class.for(Net::SMTPAuthenticationError.new(reply("535 5.7.8 <ann@example.test> refused")))

      expect(error.message).to eq("Password reset mail could not be delivered (Net::SMTPAuthenticationError 535)")
      expect(described_class.for(ArgumentError.new("ann@example.test")).message)
        .to eq("Password reset mail could not be delivered (ArgumentError)")
    end

    # A reply that starts with no number must not pass for a status: its first three characters are the server's text.
    it "leaves out a status that is no number", :aggregate_failures do
      [ Net::SMTPUnknownError.new(reply("ann@example.test")), Net::SMTPServerBusy.new("ann@example.test") ].each do |error|
        expect(described_class.for(error).message)
          .to eq("Password reset mail could not be delivered (#{error.class})")
      end
    end
  end
end

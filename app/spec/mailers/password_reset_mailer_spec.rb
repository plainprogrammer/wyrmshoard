require "rails_helper"

RSpec.describe PasswordResetMailer, :password_reset, type: :mailer do
  let(:user) { create(:user, email_address: "ann@example.test") }
  let(:link) { "https://hoard.example.org/password_reset/edit#token=a-token" }

  def text_of(mail) = mail.text_part.decoded.squish

  def html_of(mail) = Nokogiri::HTML5(mail.html_part.decoded)

  describe ".link" do
    it "addresses the user from the configured sender with the link in both parts", :aggregate_failures do
      mail = described_class.link(user, "a-token")

      expect(mail.to).to eq([ "ann@example.test" ])
      expect(mail.from).to eq([ ActionMailer::Base.default_params.fetch(:from) ])
      expect(mail.subject).to eq("Reset your Wyrm's Hoard password")
      expect(mail.mime_type).to eq("multipart/alternative")
      expect(text_of(mail)).to include(link)
      expect(html_of(mail).css("a").map { it["href"] }).to include(link)
      expect(html_of(mail).text).to include(link)

      sentences = include("Someone asked for a link to set a new password", "https://hoard.example.org/",
        "This link works once and for 30 minutes.",
        "If you didn't ask for this, you can ignore this email. Your password is unchanged.")
      expect([ text_of(mail), html_of(mail).text.squish ]).to all(sentences)
    end

    it "states the link's lifetime" do
      stub_const("PasswordReset::LIFETIME", 45.minutes)

      expect(text_of(described_class.link(user, "a-token"))).to include("for 45 minutes.")
    end

    it "is plain, with no image, colour, font or inline style", :aggregate_failures do
      html = html_of(described_class.link(user, "a-token"))

      expect(html.css("img, link, script, font, [style], [color], [bgcolor]")).to be_empty
      expect(html.css("style").text).not_to include("{")
    end
  end

  # A delivery's lines can quote the recipient, and the debug one is the whole message (decision 9).
  it "leaves Action Mailer with no logger, so it logs nothing" do
    expect(ActionMailer::Base.logger).to be_nil
  end
end

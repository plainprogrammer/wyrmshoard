require "rails_helper"

RSpec.describe EmailConfirmationMailer, :password_reset, type: :mailer do
  let(:user) { create(:user, name: "Zanthe Quill", email_address: "ann@example.test") }
  let(:link) { "https://hoard.example.org/email_confirmation/edit#token=a-token" }

  def text_of(mail) = mail.text_part.decoded.squish

  def html_of(mail) = Nokogiri::HTML5(mail.html_part.decoded)

  def both(mail) = [ text_of(mail), html_of(mail).text.squish ]

  def links_of(mail) = html_of(mail).css("a").map { it["href"] }

  shared_examples "a plain message that names no one" do
    it "is plain, with no image, colour, font or inline style", :aggregate_failures do
      html = html_of(mail)

      expect(html.css("img, link, script, font, [style], [color], [bgcolor]")).to be_empty
      expect(html.css("style").text).not_to include("{")
    end

    it "names no one", :aggregate_failures do
      both(mail).each { expect(it).not_to include("Zanthe", "Quill") }
    end
  end

  describe ".link" do
    let(:mail) { described_class.link(user, "a-token") }

    it "addresses the user from the configured sender with the link in both parts", :aggregate_failures do
      expect(mail.to).to eq([ "ann@example.test" ])
      expect(mail.from).to eq([ ActionMailer::Base.default_params.fetch(:from) ])
      expect(mail.subject).to eq("Confirm your email for Wyrm's Hoard")
      expect(mail.mime_type).to eq("multipart/alternative")
      expect(text_of(mail)).to include(link)
      expect(links_of(mail)).to include(link)

      sentences = include("https://hoard.example.org/", "Open this link to confirm your email:", link, "It works for 24 hours.",
        "If your password doesn't work, use \"Forgot your password?\" on the sign-in page.",
        "If you didn't sign up, you can ignore this email.")
      expect(both(mail)).to all(sentences)
    end

    it "states the link's lifetime" do
      stub_const("EmailConfirmation::LIFETIME", 48.hours)

      expect(text_of(mail)).to include("It works for 48 hours.")
    end

    it_behaves_like "a plain message that names no one"
  end

  describe ".already_registered" do
    let(:mail) { described_class.already_registered(user) }
    let(:sign_in_url) { "https://hoard.example.org/session/new" }
    let(:reset_url) { "https://hoard.example.org/password_reset/new" }

    it "says an account exists and links sign-in and password reset in both parts", :aggregate_failures do
      expect(mail.to).to eq([ "ann@example.test" ])
      expect(mail.from).to eq([ ActionMailer::Base.default_params.fetch(:from) ])
      expect(mail.subject).to eq("You already have a Wyrm's Hoard account")
      expect(mail.mime_type).to eq("multipart/alternative")
      expect(links_of(mail)).to include(sign_in_url, reset_url)

      sentences = include("https://hoard.example.org/", "Someone entered this address to sign up. An account already uses it.",
        sign_in_url, reset_url, "If this wasn't you, you can ignore this email. Your account is unchanged.")
      expect(both(mail)).to all(sentences)
    end

    it_behaves_like "a plain message that names no one"
  end
end

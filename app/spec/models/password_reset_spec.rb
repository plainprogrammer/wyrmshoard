require "rails_helper"

RSpec.describe PasswordReset, type: :model do
  describe ".available?" do
    it "is available only with mail delivery and an address", :aggregate_failures do
      address = PasswordResetHelpers::URL_OPTIONS
      [ [ false, nil, false, false ], [ true, nil, false, true ], [ false, address, false, false ],
        [ true, address, true, false ] ].each do |delivery, url, available, missing|
        allow(Rails.configuration.x).to receive_messages(mail_delivery: delivery, instance_url: url)

        expect([ described_class.available?, described_class.url_missing? ]).to eq([ available, missing ])
      end
    end
  end

  describe ".token_in" do
    let(:token) { "eyJf+x/y==--0a1b" }

    it "turns a pasted link into its token", :aggregate_failures do
      link = "https://hoard.example.org/password_reset/edit#token=#{token}"
      [ token, link, "<#{link}>", "  #{link}\n", "#{link} sent from my phone",
        link.sub(token, "eyJf+x%2Fy%3D%3D--0a1b") ].each do |entered|
        expect(described_class.token_in(entered)).to eq(token), entered.inspect
      end
    end

    it "reads nothing from what is no text", :aggregate_failures do
      [ nil, [ "a" ], { "a" => "b" }, "", "%zz", "%ff%fe", "abc\xff\xfe", "\xff".b ].each do |entered|
        expect(described_class.token_in(entered)).to eq(""), entered.inspect
      end
    end
  end

  describe ".link_for" do
    it "builds the link from the setting", :aggregate_failures do
      { PasswordResetHelpers::URL_OPTIONS.merge(port: 8443) => "https://hoard.example.org:8443",
        PasswordResetHelpers::URL_OPTIONS => "https://hoard.example.org" }.each do |options, origin|
        allow(Rails.configuration.x).to receive(:instance_url).and_return(options)

        expect(described_class.link_for("abc")).to eq("#{origin}/password_reset/edit#token=abc")
      end
    end
  end
end

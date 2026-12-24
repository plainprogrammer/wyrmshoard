require "rails_helper"
require Rails.root.join("lib/wyrms_hoard/mail_settings").to_s

# The mailer's settings from the environment (spec 112). Nothing here opens a connection: the session examples use
# Mail::SMTP's private build_smtp_session, so a gem update that changes how the settings map to a session fails them
# (spec 112, "Verification plan").
RSpec.describe WyrmsHoard::MailSettings do
  def name_of(key) = described_class::NAMES.fetch(key)

  def environment(**values) = values.transform_keys { name_of(it) }

  def settings(**values) = described_class.from_env(environment(**values))

  # A configured instance's settings: address and sender, plus what the example adds.
  def smtp(**values) = settings(address: "smtp.example.org", from: "hoard@example.org", **values).smtp_settings

  def session(**values) = Mail::SMTP.new(smtp(**values)).send(:build_smtp_session)

  def tls_context(session) = session.instance_variable_get(session.tls? ? :@ssl_context_tls : :@ssl_context_starttls)

  it "reads these nine names" do
    expect(described_class::NAMES.values).to eq(%w[
      WYRMS_HOARD_SMTP_ADDRESS WYRMS_HOARD_SMTP_PORT WYRMS_HOARD_SMTP_USERNAME WYRMS_HOARD_SMTP_PASSWORD
      WYRMS_HOARD_SMTP_AUTHENTICATION WYRMS_HOARD_SMTP_TLS WYRMS_HOARD_SMTP_TLS_VERIFY WYRMS_HOARD_SMTP_DOMAIN
      WYRMS_HOARD_MAILER_FROM_ADDRESS
    ])
  end

  describe ".from_env with nothing set" do
    it "configures neither SMTP nor a sender", :aggregate_failures do
      read = described_class.from_env({ "PATH" => "/usr/bin" })

      expect(read.smtp_settings).to be_nil
      expect(read.from).to be_nil
    end

    it "reads an empty value and one of only spaces as unset, for every variable", :aggregate_failures do
      [ "", "   " ].each do |blank|
        read = described_class.from_env(described_class::NAMES.values.to_h { [ it, blank ] })

        expect([ read.smtp_settings, read.from ]).to eq([ nil, nil ]), blank.inspect
      end
    end

    it "takes ENV itself" do
      expect { described_class.from_env(ENV) }.not_to raise_error
    end
  end

  describe "#smtp_settings" do
    it "holds port 587, required STARTTLS and nothing else beside the address by default" do
      expect(smtp).to eq({ address: "smtp.example.org", port: 587, enable_starttls: :always })
    end

    it "authenticates a user name with plain by default" do
      expect(smtp(username: "hoard", password: "s3cr3t")).to eq(
        { address: "smtp.example.org", port: 587, enable_starttls: :always,
          user_name: "hoard", password: "s3cr3t", authentication: :plain })
    end

    it "is a new, unfrozen Hash each time", :aggregate_failures do
      read = settings(address: "smtp.example.org", from: "hoard@example.org")

      expect(read.smtp_settings).not_to be_frozen
      expect(read.smtp_settings).not_to equal(read.smtp_settings)
    end

    it "removes surrounding spaces from every value but the password, which it takes as written" do
      expect(settings(address: " smtp.example.org ", from: " hoard@example.org ", port: " 2525 ", username: " hoard ",
        password: "  s3cr3t  ", authentication: " login ", tls: " starttls ", tls_verify: " false ",
        domain: " mail.example.org ").smtp_settings).to eq(
          { address: "smtp.example.org", port: 2525, enable_starttls: :always, user_name: "hoard",
            password: "  s3cr3t  ", authentication: :login, domain: "mail.example.org", openssl_verify_mode: "none" })
    end

    it "reads AUTHENTICATION=LOGIN, DOMAIN and a leading zero in PORT (AC-1.5)", :aggregate_failures do
      read = smtp(username: "hoard", password: " s3cr3t ", authentication: "LOGIN", domain: "mail.example.org", port: "0587")

      expect(read.values_at(:authentication, :domain, :password, :port)).to eq([ :login, "mail.example.org", " s3cr3t ", 587 ])
    end

    it "reads TLS in any case" do
      expect(smtp(tls: "TLS")).to eq({ address: "smtp.example.org", port: 465, tls: true })
    end

    it "accepts an IPv6 address" do
      expect(smtp(address: "2001:db8::25")[:address]).to eq("2001:db8::25")
    end
  end

  describe "the session built from the settings" do
    it "uses implicit TLS and no STARTTLS for port 465 or TLS=tls (AC-1.2)", :aggregate_failures do
      { { port: "465" } => 465, { tls: "tls" } => 465, { tls: "tls", port: "2465" } => 2465 }.each do |values, port|
        built = session(**values)

        expect([ built.port, built.tls?, built.starttls? ]).to eq([ port, true, false ]), values.inspect
      end
    end

    it "requires STARTTLS and uses no implicit TLS by default and for TLS=starttls (AC-1.3)", :aggregate_failures do
      [ {}, { port: "2525" }, { tls: "starttls" }, { tls: "starttls", port: "2525" }, { tls: "starttls", port: "465" } ].each do |values|
        built = session(**values)

        expect([ built.tls?, built.starttls_always?, built.starttls_auto? ]).to eq([ false, true, false ]), values.inspect
      end
    end

    it "uses neither TLS nor STARTTLS and no authentication for TLS=none, on port 25 unless set (AC-1.4)", :aggregate_failures do
      { { tls: "none" } => 25, { tls: "none", port: "2525" } => 2525 }.each do |values, port|
        built = session(**values)

        expect([ built.port, built.tls?, built.starttls? ]).to eq([ port, false, false ]), values.inspect
        expect(smtp(**values).keys).not_to include(:user_name, :password, :authentication)
      end
    end

    it "skips verification of the certificate when TLS_VERIFY is off (AC-1.6)", :aggregate_failures do
      [ "0", "false", "no", "off", "FALSE" ].product([ "starttls", "tls" ]).each do |value, tls|
        expect(tls_context(session(tls:, tls_verify: value)).verify_mode).to eq(OpenSSL::SSL::VERIFY_NONE), "#{value} #{tls}"
      end
    end

    it "verifies the certificate and its host name when TLS_VERIFY is on or unset (AC-1.6)", :aggregate_failures do
      [ nil, "1", "true", "yes", "on", "TRUE" ].product([ "starttls", "tls" ]).each do |value, tls|
        context = tls_context(session(tls:, **{ tls_verify: value }.compact))

        expect([ context.verify_mode, context.verify_hostname ]).to eq([ OpenSSL::SSL::VERIFY_PEER, true ]), "#{value.inspect} #{tls}"
      end
    end
  end

  describe "#from" do
    it "accepts the forms a real sender takes, so the boot check refuses none of them", :aggregate_failures do
      [ "hoard@example.org", "<hoard@example.org>", "Acme Inc. <hoard@example.org>", "Dungeon Hörd <hoard@example.org>",
        %("Hoard, Inc" <hoard@example.org>), "no-reply+hoard@mail.example.co.uk", "hoard@localhost" ].each do |from|
        expect(settings(from:).from).to eq(from), from
      end
    end

    it "is the sender as given, with or without SMTP", :aggregate_failures do
      expect(settings(from: "Wyrm's Hoard <hoard@example.org>").from).to eq("Wyrm's Hoard <hoard@example.org>")
      expect(settings(address: "smtp.example.org", from: "hoard@example.org").from).to eq("hoard@example.org")
    end
  end

  describe "#apply" do
    let(:config) { ActiveSupport::OrderedOptions.new }

    it "touches nothing when nothing is set" do
      settings.apply(config)

      expect(config).to eq({})
    end

    it "sets only the default sender when only a sender is set, keeping the other defaults" do
      config.default_options = { from: "from@example.com", reply_to: "desk@example.org" }
      settings(from: "hoard@example.org").apply(config)

      expect(config).to eq({ default_options: { from: "hoard@example.org", reply_to: "desk@example.org" } })
    end

    it "sets SMTP delivery, its settings and the sender when SMTP is configured" do
      settings(address: "smtp.example.org", from: "hoard@example.org").apply(config)

      expect(config).to eq({ delivery_method: :smtp, default_options: { from: "hoard@example.org" },
        smtp_settings: { address: "smtp.example.org", port: 587, enable_starttls: :always } })
    end
  end

  describe "#inspect" do
    it "shows no value and keeps nothing of the environment, so a console or a log line can't print a secret", :aggregate_failures do
      env = environment(address: "smtp.example.org", from: "hoard@example.org", username: "hoard-account", password: "s3cr3t-pw")
      read = described_class.from_env(env.merge("SECRET_KEY_BASE" => "another-secret"))

      expect(read.inspect).to eq("#<WyrmsHoard::MailSettings>")
      expect(read.instance_variables).to contain_exactly(:@from, :@smtp)
    end
  end

  describe "a mistake (AC-3.1)" do
    # Raises, naming +names+, with none of the values given in the message and no cause that could quote one.
    def expect_refusal(env, *names)
      expect { described_class.from_env(env) }.to raise_error(ArgumentError) do |error|
        expect(error.message).to include(*names)
        env.each_value { expect(error.message).not_to include(it.strip) }
        expect(error.cause).to be_nil
      end
    end

    let(:valid) { { address: "smtp.example.org", from: "hoard@example.org" } }

    it "refuses another SMTP variable without ADDRESS", :aggregate_failures do
      (described_class::NAMES.keys - %i[address from]).each do |key|
        expect_refusal(environment(key => "lonely-value"), name_of(key), name_of(:address))
      end
    end

    it "refuses an SMTP name it doesn't know, with or without ADDRESS", :aggregate_failures do
      %w[HOST USER_NAME].each do |suffix|
        unknown = "#{described_class::PREFIX}SMTP_#{suffix}"

        expect_refusal({ unknown => "mail.invalid.test" }, unknown)
        expect_refusal(environment(**valid).merge(unknown => "mail.invalid.test"), unknown)
      end
    end

    it "ignores an SMTP name it doesn't know whose value is blank" do
      expect { described_class.from_env({ "#{described_class::PREFIX}SMTP_HOST" => " " }) }.not_to raise_error
    end

    it "refuses ADDRESS without a sender" do
      expect_refusal(environment(address: "smtp.example.org"), name_of(:from))
    end

    it "refuses a user name without a password, and a password without a user name", :aggregate_failures do
      expect_refusal(environment(**valid, username: "lonely-account"), name_of(:password))
      expect_refusal(environment(**valid, password: "s3cr3t-pw"), name_of(:username))
    end

    it "refuses AUTHENTICATION without a user name" do
      expect_refusal(environment(**valid, authentication: "plain"), name_of(:authentication), name_of(:username))
    end

    it "refuses an ADDRESS with a scheme, a port, a space or brackets", :aggregate_failures do
      [ "smtp://mail.invalid.test", "mail.invalid.test:587", "mail invalid.test", "mail.invalid.test/path",
        "[2001:db8::25", "2001:db8::25]" ].each do |address|
        expect_refusal(environment(**valid, address:), name_of(:address))
      end
    end

    it "refuses a sender that isn't exactly one address with a local part and a domain, with or without SMTP", :aggregate_failures do
      [ "s3cr3t-p4ss:w0rd!", "lonely-hoard", "hoard@", "@invalid.test", "one@invalid.test, two@invalid.test",
        "Team: one@invalid.test;", "Hoard <>", "Hoard hoard@invalid.test",
        "hoard@invalid.test\r\nBcc: eve@invalid.test" ].each do |from|
        expect_refusal(environment(from:), name_of(:from))
        expect_refusal(environment(**valid, from:), name_of(:from))
      end
    end

    it "refuses a PORT that isn't a number from 1 to 65535, saying what is", :aggregate_failures do
      [ "0", "65536", "-25", "+25", "5_87", "25.0", "s3cr3t-pw" ].each do |port|
        expect_refusal(environment(**valid, port:), name_of(:port), "1 to 65535")
      end
    end

    it "refuses a TLS, TLS_VERIFY or AUTHENTICATION outside its values, saying what they are", :aggregate_failures do
      expect_refusal(environment(**valid, tls: "ssl-please"), name_of(:tls), "starttls, tls, none")
      expect_refusal(environment(**valid, tls_verify: "maybe"), name_of(:tls_verify), "1, true, yes, on, 0, false, no, off")
      expect_refusal(environment(**valid, username: "hoard-account", password: "s3cr3t-pw", authentication: "cram_md5"),
        name_of(:authentication), "plain, login")
    end
  end
end

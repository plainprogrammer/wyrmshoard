require "rails_helper"
require Rails.root.join("lib/wyrms_hoard/mail_settings").to_s
require "open3"
require "tmpdir"

# What Action Mailer is set to in a booted process (spec 112). Each example boots the app in a child process, because an
# environment file is read once, builds one message and never delivers it, so nothing here opens a connection. No child
# gets a master key, every mail variable is set or removed (a developer's export can't change an example), and all five
# databases are on scratch paths.
RSpec.describe "The mailer at boot", type: :config do # rubocop:disable RSpec/DescribeClass -- boots the app, not a class
  # Prints, on the last line, what Action Mailer holds and what a message it builds would be sent with.
  def probe = <<~'RUBY'
    mailer = Class.new(ApplicationMailer) do
      def probe = mail(to: "reader@example.net", subject: "probe", body: "probe")
    end
    message = mailer.probe.message
    puts JSON.generate(delivery_method: ActionMailer::Base.delivery_method, smtp_settings: ActionMailer::Base.smtp_settings,
      message_delivery: message.delivery_method.class.name, from: message.from, from_names: message[:from].display_names)
  RUBY

  def name_of(key) = WyrmsHoard::MailSettings::NAMES.fetch(key)

  def environment(**values) = values.transform_keys { name_of(it) }

  # Every mail variable removed, the ones a developer's shell exports under the SMTP prefix included.
  def no_mail_variables
    exported = ENV.keys.select { it.start_with?(WyrmsHoard::MailSettings::SMTP_PREFIX) }
    (WyrmsHoard::MailSettings::NAMES.values + exported).to_h { [ it, nil ] }
  end

  def local_storage_files = Dir[Rails.root.join("storage/{production,development}*").to_s].sort

  # Boots +rails_env+ with the mail variables of +mail+ alone and returns standard output, standard error and status.
  def boot(rails_env, mail = {})
    Dir.mktmpdir("wyrms-hoard-mailer-boot") do |scratch|
      databases = { "DATABASE_URL" => "primary", "CACHE_DATABASE_URL" => "cache", "QUEUE_DATABASE_URL" => "queue",
        "CABLE_DATABASE_URL" => "cable", "PRICES_DATABASE_URL" => "prices" }.transform_values { "sqlite3:#{scratch}/#{it}.sqlite3" }
      env = no_mail_variables.merge(databases, "RAILS_ENV" => rails_env, "SECRET_KEY_BASE" => "a" * 128,
        "SECRET_KEY_BASE_DUMMY" => nil, "RAILS_MASTER_KEY" => nil, **mail)
      before = local_storage_files
      result = Open3.capture3(env, Rails.root.join("bin/rails").to_s, "runner", probe, chdir: Rails.root.to_s)
      expect(local_storage_files).to eq(before)
      result
    end
  end

  # The probe's answer from a boot that must succeed.
  def mailer_in(rails_env, mail = {})
    out, err, status = boot(rails_env, mail)
    expect(status).to be_success, err
    JSON.parse(out.lines.last)
  end

  let(:configured) do
    environment(address: "smtp.example.org", username: "hoard-account", password: "s3cr3t-pw", from: "hoard@example.org")
  end
  let(:configured_settings) do
    { "address" => "smtp.example.org", "port" => 587, "user_name" => "hoard-account", "password" => "s3cr3t-pw",
      "authentication" => "plain", "enable_starttls" => "always", "open_timeout" => 5, "read_timeout" => 5 }
  end
  # Rails' own, which is what an instance that sends no mail had before spec 112.
  let(:untouched_settings) do
    { "address" => "localhost", "port" => 25, "domain" => "localhost.localdomain", "user_name" => nil, "password" => nil,
      "authentication" => nil, "enable_starttls_auto" => true, "open_timeout" => 5, "read_timeout" => 5 }
  end

  it "sends through the configured server, from the configured address, in production (AC-1.1)", :aggregate_failures do
    mailer = mailer_in("production", configured)

    expect(mailer).to include("delivery_method" => "smtp", "message_delivery" => "Mail::SMTP", "from" => [ "hoard@example.org" ])
    expect(mailer["smtp_settings"]).to eq(configured_settings)
  end

  it "sends from a sender with a display name, with SMTP not configured (AC-1.7)", :aggregate_failures do
    mailer = mailer_in("production", environment(from: "Wyrm's Hoard <hoard@example.org>"))

    expect(mailer).to include("from" => [ "hoard@example.org" ], "from_names" => [ "Wyrm's Hoard" ])
    expect(mailer["smtp_settings"]).to eq(untouched_settings)
  end

  it "changes nothing in production with every variable removed, or empty (AC-2.1)", :aggregate_failures do
    empty = WyrmsHoard::MailSettings::NAMES.values.to_h { [ it, "" ] }

    [ {}, empty ].each do |mail|
      mailer = mailer_in("production", mail)

      expect(mailer).to include("delivery_method" => "smtp", "from" => [ "from@example.com" ]), mail.inspect
      expect(mailer["smtp_settings"]).to eq(untouched_settings), mail.inspect
    end
  end

  it "reads none of the variables in the test environment, a mistake among them included (AC-2.2)", :aggregate_failures do
    mistaken = configured.merge(environment(port: "not-a-port"), "#{WyrmsHoard::MailSettings::SMTP_PREFIX}HOST" => "mail.invalid.test")

    expect(mailer_in("test", mistaken)).to include("delivery_method" => "test", "message_delivery" => "Mail::TestMailer",
      "from" => [ "from@example.com" ])
  end

  it "has the same SMTP settings and sender in development (AC-2.3)", :aggregate_failures do
    mailer = mailer_in("development", configured)

    expect(mailer).to include("delivery_method" => "smtp", "from" => [ "hoard@example.org" ])
    expect(mailer["smtp_settings"]).to eq(configured_settings)
  end

  it "doesn't boot production with a server and no sender, and names the variable (AC-3.2)", :aggregate_failures do
    _out, err, status = boot("production", environment(address: "smtp.example.org"))

    expect(status).not_to be_success
    expect(err).to include(name_of(:from))
  end

  it "prints no value when a boot fails on a password given as the sender or the port (AC-3.3)", :aggregate_failures do
    secret = "s3cr3t-p4ss:w0rd!"

    { from: environment(address: "smtp.example.org", from: secret),
      port: environment(address: "smtp.example.org", from: "hoard@example.org", port: secret) }.each do |key, mail|
      out, err, status = boot("production", mail)

      expect(status).not_to be_success, key.to_s
      expect(err).to include(name_of(key))
      expect(out + err).not_to include(secret), key.to_s
    end
  end
end

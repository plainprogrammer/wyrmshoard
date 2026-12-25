# Password reset in specs (spec 126): the test environment reads no mail variable (spec 112 decision 6), so
# `:password_reset` turns the feature on for one example and restores both settings after it.
module PasswordResetHelpers
  # The instance's address while the tag is on.
  URL_OPTIONS = { protocol: "https", host: "hoard.example.org" }.freeze
end

RSpec.configure do |config|
  # Request, job and system examples don't empty the test deliveries themselves, and an example that sends one would
  # fail a later one that expects none.
  config.before { ActionMailer::Base.deliveries.clear }
  config.after { ActionMailer::Base.deliveries.clear }

  config.around(:each, :password_reset) do |example|
    settings = Rails.configuration.x
    previous = [ settings.mail_delivery, settings.instance_url ]
    settings.mail_delivery = true
    settings.instance_url = PasswordResetHelpers::URL_OPTIONS
    example.run
  ensure
    settings.mail_delivery, settings.instance_url = previous
  end
end

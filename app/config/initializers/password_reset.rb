require_relative "../../lib/wyrms_hoard/mail_settings"

# Password reset by email (spec 126 decision 2): an instance that set up mail and gave no address starts as before, with
# the feature off, and each process says why once.
Rails.application.config.after_initialize do
  next unless PasswordReset.url_missing?

  Rails.logger.warn("Password reset by email is off, and on a hosted instance public sign-up is closed: set " \
    "#{WyrmsHoard::MailSettings::NAMES[:url]} to the address people use to reach this instance.")
end

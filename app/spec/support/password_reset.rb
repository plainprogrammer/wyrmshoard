# Password reset in specs (spec 126): the test environment reads no mail variable (spec 112 decision 6), so
# `:password_reset` turns the feature on for one example and restores both settings after it.
module PasswordResetHelpers
  # The instance's address while the tag is on.
  URL_OPTIONS = { protocol: "https", host: "hoard.example.org" }.freeze

  # A delivery method that raises, for what happens when a mail server refuses or isn't there (spec 126 decision 8).
  # It is registered as `:failing`; the `:failing_delivery` tag puts it on PasswordResetMailer and EmailConfirmationMailer
  # for one example, so the mail goes through Action Mailer's real delivery, with no stub of the mailer.
  #
  # @example
  #   PasswordResetHelpers::FailingDelivery.error = Errno::ECONNREFUSED.new
  class FailingDelivery
    class << self
      # @return [Exception] what each delivery raises; a refused connection unless the example sets another
      attr_accessor :error
      # @return [Integer] how many deliveries the example has tried
      attr_accessor :attempts
    end

    # @return [Hash] what Action Mailer configured the method with
    attr_reader :settings

    # @api private
    def initialize(settings) = @settings = settings

    # Counts the attempt and raises {.error}.
    #
    # @param _mail [Mail::Message]
    # @raise [Exception] always
    def deliver!(_mail)
      self.class.attempts += 1
      raise self.class.error
    end
  end
end

ActionMailer::Base.add_delivery_method :failing, PasswordResetHelpers::FailingDelivery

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

  config.around(:each, :failing_delivery) do |example|
    failing = PasswordResetHelpers::FailingDelivery
    mailers = [ PasswordResetMailer, EmailConfirmationMailer ]
    previous = mailers.map(&:delivery_method)
    mailers.each { it.delivery_method = :failing }
    failing.error = Errno::ECONNREFUSED.new
    failing.attempts = 0
    example.run
  ensure
    mailers.zip(previous).each { |mailer, method| mailer.delivery_method = method }
    failing.error = failing.attempts = nil
  end
end

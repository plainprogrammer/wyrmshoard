# Deletes unconfirmed accounts every night (spec 175 decision 10). Idempotent: a second run right after the first deletes
# nothing. One at a time, as the sweep is cross-tenant and SQLite has one writer; a busy database is retried with a
# backoff. A run that is missed is harmless: the next one deletes what is left.
class EmailConfirmation::SweepJob < ApplicationJob
  queue_as :default

  limits_concurrency to: 1, key: "email_confirmation_sweep", duration: 15.minutes
  retry_on SQLite3::BusyException, ActiveRecord::StatementTimeout, wait: :polynomially_longer, attempts: 3

  def perform = EmailConfirmation::Sweep.call
end

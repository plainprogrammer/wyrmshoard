# Spec 119 AC-1.4: WYRMS_HOARD_PRICE_HISTORY is parsed once, into the app's configuration, which
# Prices::HistoryLevel.current reads. after_initialize, because the parser lives in app/, and because this file's hook
# must run after hosted.rb's (its name sorts first): an earlier one would see hosted mode off and accept a level a hosted
# instance can't have. A bad value raises here, so a container stops at db:prepare, before it serves. Tests never read
# the environment; examples set the configuration (the price_history: tag, spec/support/price_history.rb). The line
# logged names the level in force and whether it was set (spec 119 decision 1).
Rails.application.config.after_initialize do
  configured = Prices::HistoryLevel.configured_in(ENV, hosted: Hosted.on?) unless Rails.env.test?
  Rails.configuration.x.price_history = configured
  Rails.logger.info("price history level: #{Prices::HistoryLevel.current} (#{configured ? 'set' : 'default'})") unless Rails.env.test?
end

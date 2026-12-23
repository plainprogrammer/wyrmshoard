# Spec 102 AC-1.3: WYRMS_HOARD_HOSTED is parsed once, into the app's configuration, which Hosted.on? reads. No default
# in config/application.rb (an unset key answers empty options, never true, and a default there would be a second place
# that names the key). after_initialize, because the parser lives in app/ (Hosted). Tests never read the environment (a
# developer's exported variable mustn't switch hosted mode in the suite); examples set the configuration (the :hosted
# tag, spec/support/hosted.rb).
Rails.application.config.after_initialize do
  Rails.configuration.x.hosted = !Rails.env.test? && Hosted.enabled_in?(ENV)
end

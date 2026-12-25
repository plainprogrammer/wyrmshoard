require "ipaddr"
require "mail" # not loaded yet when an environment file runs, and its parser judges the sender

module WyrmsHoard
  # The outbound mail settings an operator gives in the environment (spec 112), and the instance's address for links
  # in email (spec 126 decision 2): the one parser of those variables, applied to Action Mailer by the production and
  # development environment files. They require it by path, so it is never autoloaded. The rules (blank is unset, what
  # each TLS value means, which mistakes stop the boot) are in the area doc.
  #
  # A refusal's message names variables and never holds a value, so two swapped lines can't put the password in a log.
  #
  # @see file:release-and-deploy.md
  class MailSettings
    # The app's prefix for environment variables. Every name below is built from it (spec 112 decision 1).
    PREFIX = "WYRMS_HOARD_"
    # What every SMTP variable's name starts with: a set one that isn't in NAMES is a typo.
    SMTP_PREFIX = "#{PREFIX}SMTP_".freeze
    # The ten variables read, by what each holds.
    NAMES = {
      address: "#{SMTP_PREFIX}ADDRESS",
      port: "#{SMTP_PREFIX}PORT",
      username: "#{SMTP_PREFIX}USERNAME",
      password: "#{SMTP_PREFIX}PASSWORD",
      authentication: "#{SMTP_PREFIX}AUTHENTICATION",
      tls: "#{SMTP_PREFIX}TLS",
      tls_verify: "#{SMTP_PREFIX}TLS_VERIFY",
      domain: "#{SMTP_PREFIX}DOMAIN",
      from: "#{PREFIX}MAILER_FROM_ADDRESS",
      url: "#{PREFIX}URL"
    }.transform_values(&:freeze).freeze

    # `cram_md5` is left out: the mail library's SMTP client calls it deprecated.
    AUTHENTICATIONS = %w[plain login].freeze
    TLS_MODES = %w[starttls tls none].freeze
    # The port of a TLS mode when none is given: implicit TLS and a plain relay have their own, the rest submit.
    DEFAULT_PORTS = { "tls" => 465, "none" => 25, "starttls" => 587 }.freeze
    VERIFY_VALUES = %w[1 true yes on].freeze
    NO_VERIFY_VALUES = %w[0 false no off].freeze
    # Says the instance is served over HTTPS when it is exactly "true", as production reads it. Read only to refuse an
    # http address; it is no mail setting, so it is not in NAMES.
    HTTPS = "#{PREFIX}HTTPS".freeze
    # The whole of an address (spec 126 decision 2): the scheme, a host name, IPv4 or bracketed IPv6 address, an
    # optional port and an optional trailing slash, which leaves no room for a user name, a path, a query or a fragment.
    # `/i` also matches some letters outside ASCII (`ſ` for s), so the text is checked to be ASCII beside it.
    URL_SHAPE = %r{\A(https?)://(\[[0-9a-f:.]+\]|[a-z0-9_.-]+)(?::(\d+))?/?\z}i
    # A host name: labels of letters, digits, "_" and inner hyphens, between single dots, with the root's dot allowed.
    HOST_NAME = /\A(?:[a-z0-9_](?:[a-z0-9_-]*[a-z0-9_])?\.)*[a-z0-9_](?:[a-z0-9_-]*[a-z0-9_])?\.?\z/
    # The port a link need not state.
    SCHEME_PORTS = { "http" => 80, "https" => 443 }.freeze
    private_constant :AUTHENTICATIONS, :TLS_MODES, :DEFAULT_PORTS, :VERIFY_VALUES, :NO_VERIFY_VALUES, :HTTPS, :URL_SHAPE,
      :HOST_NAME, :SCHEME_PORTS

    # Reads the settings from an environment. Pure: it reads nothing but its argument, so it is safe to call again.
    #
    # @param env [#[], #keys] the environment (`ENV`, or a Hash)
    # @return [MailSettings] what is configured, which may be nothing
    # @raise [ArgumentError] for a mistake: its message names the variable and holds no value, and it has no cause
    def self.from_env(env) = new(env)

    # @return [String, nil] the sender as the operator wrote it (surrounding spaces removed), or nil when none is set
    attr_reader :from

    # @api private
    def initialize(env)
      @env = env
      refuse_unknown_names
      @from = read_from
      @smtp = read_smtp
      @url_options = read_url
      remove_instance_variable(:@env) # the whole environment, secrets and all, is wanted only while parsing
    end
    private_class_method :new

    # The settings for Action Mailer's SMTP delivery.
    #
    # @return [Hash, nil] nil when SMTP isn't configured; else a new, unfrozen Hash each call, because Action Mailer
    #   writes its timeouts into the one it is given
    def smtp_settings = @smtp&.dup

    # Whether SMTP is configured, so that mail leaves the instance.
    #
    # @return [Boolean]
    def delivers? = !@smtp.nil?

    # The instance's address, as URL helpers and Action Mailer take it (spec 126 decision 2).
    #
    # @return [Hash, nil] nil when no address is set; else a new Hash each call of `protocol`, `host` (lowercased, an
    #   IPv6 address in its brackets) and, only when it isn't the scheme's own, `port`
    def url_options = @url_options&.dup

    # Shows no value, because the settings hold the password.
    #
    # @return [String] the class's name alone
    def inspect = "#<#{self.class.name}>"

    # Puts what is configured on Action Mailer's configuration and touches nothing else: the SMTP delivery method and
    # settings only when SMTP is configured, the default sender only when one is set (other default options are kept),
    # the default URL options only when there is an address (they are replaced, so no environment's placeholder stays).
    #
    # @param config [ActiveSupport::OrderedOptions] `config.action_mailer`
    # @return [void]
    def apply(config)
      if @smtp
        config.delivery_method = :smtp
        config.smtp_settings = smtp_settings
      end
      config.default_options = config.default_options.to_h.merge(from:) if from
      config.default_url_options = url_options if @url_options
    end

    private

    # The value of a variable, or nil when it is unset or blank. The password is taken as written.
    def value(key)
      raw = @env[NAMES.fetch(key)].to_s
      return if raw.strip.empty?

      key == :password ? raw : raw.strip
    end

    def refuse(message) = raise(ArgumentError, message, cause: nil)

    def refuse_unknown_names
      unknown = @env.keys.find do |name|
        name.start_with?(SMTP_PREFIX) && !NAMES.value?(name) && !@env[name].to_s.strip.empty?
      end
      refuse "#{unknown} is not a mail setting; the settings are #{NAMES.values.join(', ')}" if unknown
    end

    def read_from
      from = value(:from)
      refuse "#{NAMES[:from]} must be one address, as a@b.example or Name <a@b.example>" if from && !one_address?(from)
      from
    end

    # Whether the mail library's own parser, which delivery uses, reads exactly one mailbox. Its errors quote what they
    # were given, so none leaves this method (the refusal is raised outside the rescue).
    def one_address?(text)
      list = Mail::AddressList.new(text)
      mailbox = list.addresses.first
      list.addresses.one? && list.group_names.empty? && !mailbox.local.to_s.empty? && !mailbox.domain.to_s.empty?
    rescue StandardError
      false
    end

    def read_smtp
      address = value(:address)
      return refuse_settings_without_address unless address

      refuse_bad_address(address)
      refuse "#{NAMES[:address]} is set, so #{NAMES[:from]} must be set too" unless from

      tls, port = read_tls_and_port
      { address:, port:, domain: value(:domain), openssl_verify_mode: ("none" unless verify?) }.compact
        .merge(authentication_settings, tls_settings(tls))
    end

    def refuse_settings_without_address
      orphan = NAMES.except(:address, :from, :url).keys.find { value(it) }
      refuse "#{NAMES[orphan]} is set, but #{NAMES[:address]} isn't" if orphan
    end

    # A colon alone is a scheme or a port; two or more are an IPv6 address.
    def refuse_bad_address(address)
      return unless address.match?(%r{[\s/\[\]]}) || address.count(":") == 1

      refuse "#{NAMES[:address]} must be a host name or an IP address, with no scheme, port, space or brackets"
    end

    # The message describes the shape in words, so that no refused value (a bare scheme included) can be part of it.
    def read_url
      text = value(:url)
      return unless text

      scheme, host, port = url_parts(text)
      unless scheme
        refuse "#{NAMES[:url]} must be http or https, then a host name or an IP address (an IPv6 one in brackets) and an " \
          "optional port from 1 to 65535, in ASCII, with no user name or password, path, query, fragment or space"
      end
      if scheme == "http" && @env[HTTPS].to_s == "true"
        refuse "#{NAMES[:url]} must be an https address while #{HTTPS} is on: a link would open unprotected first"
      end

      { protocol: scheme, host:, port: (port unless port == SCHEME_PORTS[scheme]) }.compact
    end

    # The scheme, host and port of an address that can be used, or nil.
    def url_parts(text)
      match = text.ascii_only? && URL_SHAPE.match(text)
      return unless match

      scheme, host = match.captures.first(2).map(&:downcase)
      port = match[3]&.to_i
      return unless host?(host)
      return if port && !port.between?(1, 65_535)

      [ scheme, host, port ]
    end

    # Whether a host the address's shape let through is one: a bracketed one an IPv6 address, one of digits and dots an
    # IPv4 address (so that "999.1.1.1" is a typo and no name), any other a host name.
    def host?(host)
      return IPAddr.new(host[1...-1]).ipv6? if host.start_with?("[")
      return IPAddr.new(host).ipv4? if host.match?(/\A[\d.]+\z/)

      HOST_NAME.match?(host)
    rescue IPAddr::Error
      false
    end

    def read_tls_and_port
      mode = one_of(:tls, TLS_MODES)
      port = read_port
      mode ||= port == DEFAULT_PORTS["tls"] ? "tls" : "starttls"
      [ mode, port || DEFAULT_PORTS.fetch(mode) ]
    end

    def read_port
      text = value(:port)
      return unless text

      port = text.match?(/\A\d+\z/) ? text.to_i : 0
      refuse "#{NAMES[:port]} must be a number from 1 to 65535" unless port.between?(1, 65_535)
      port
    end

    # The value of a variable that takes one of +allowed+, in any case, or nil when unset.
    def one_of(key, allowed)
      text = value(key)&.downcase
      refuse "#{NAMES[key]} must be one of #{allowed.join(', ')}" if text && !allowed.include?(text)
      text
    end

    def verify?
      text = one_of(:tls_verify, VERIFY_VALUES + NO_VERIFY_VALUES)
      !NO_VERIFY_VALUES.include?(text)
    end

    def authentication_settings
      user_name = value(:username)
      password = value(:password)
      authentication = one_of(:authentication, AUTHENTICATIONS)
      refuse "#{NAMES[:username]} is set, so #{NAMES[:password]} must be set too" if user_name && !password
      refuse "#{NAMES[:password]} is set, so #{NAMES[:username]} must be set too" if password && !user_name
      refuse "#{NAMES[:authentication]} is set, so #{NAMES[:username]} must be set too" if authentication && !user_name
      return {} unless user_name

      { user_name:, password:, authentication: (authentication || "plain").to_sym }
    end

    # `tls` goes without any `enable_starttls*`, which the library refuses beside it; `none` says `false`, because left
    # out the library would try STARTTLS.
    def tls_settings(mode)
      case mode
      when "tls" then { tls: true }
      when "starttls" then { enable_starttls: :always }
      else { enable_starttls: false }
      end
    end
  end
end

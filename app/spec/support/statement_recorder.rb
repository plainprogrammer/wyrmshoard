# Records each SQL statement a block runs with the database it ran on and whether a price view was rendering, so a spec can tell a
# view's statements from the controller's and the prices file's from the primary's (spec 101 FR-2). It is subscribed as an object
# with `start` and `finish`, so a render's start is seen before the statements it runs. Cached statements, schema lookups and
# transaction statements are left out, as `QueryCounting` leaves them out.
#
# @example
#   recorder = StatementRecorder.new
#   ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { get catalog_entry_path(entry) }
#   recorder.statements.select(&:rendering)
#
# @api private
class StatementRecorder
  # The notifications to subscribe it to.
  EVENTS = /\A(sql\.active_record|render_template\.action_view|render_partial\.action_view)\z/

  # The partials that make up the price block, the note under a table or list and a wish row's prices, which must run no
  # statement of any kind.
  PRICE_VIEWS = %r{/(catalog/entries/_price|collections/_price_note|wishes/_prices)\.html\.erb\z}

  # One statement: the name of the database's configuration (`primary`, `prices`), its SQL, whether a page's template had begun to
  # render, and whether it ran inside a price partial.
  Statement = Data.define(:database, :sql, :rendering, :in_price_view)

  # @return [Array<StatementRecorder::Statement>] in the order they ran
  attr_reader :statements

  # @return [StatementRecorder]
  def initialize
    @statements = []
    @rendering = false
    @price_views = 0
  end

  # Called by the notification before an event runs.
  #
  # @param name [String] the event
  # @param _id [String]
  # @param payload [Hash]
  # @return [void]
  def start(name, _id, payload)
    case name
    when "render_template.action_view" then @rendering = true
    when "render_partial.action_view" then @price_views += 1 if price_view?(payload)
    end
  end

  # Called by the notification after an event ran.
  #
  # @param name [String] the event
  # @param _id [String]
  # @param payload [Hash]
  # @return [void]
  def finish(name, _id, payload)
    case name
    when "render_partial.action_view" then @price_views -= 1 if price_view?(payload)
    when "sql.active_record" then record(payload)
    end
  end

  private
    def price_view?(payload) = payload[:identifier].to_s.match?(PRICE_VIEWS)

    def record(payload)
      return if payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name])

      @statements << Statement.new(payload[:connection].pool.db_config.name, payload[:sql], @rendering, @price_views.positive?)
    end
end

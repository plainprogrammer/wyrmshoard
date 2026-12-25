module ApplicationHelper
  # Whether someone is signed in, so the page shows the collection parts (spec 023 FR-4). It reads what the controller's
  # before-actions resolved (Current.user), never the session cookie again, and never the open catalog setting.
  def collector? = Current.user.present?

  # The working collection's name as a title, a label or the switch says it (spec 113 decision 9). Needs a signed-in
  # request.
  #
  # @return [String] "My collection" or "Household collection"
  def collection_name = Current.account.shared? ? "Household collection" : "My collection"

  # The layout's `<title>`: what the page set with `content_for :title`, or the app's name. In the household collection a
  # page that reads or writes the working collection gains " · Household" before " · Wyrm's Hoard", unless its title
  # names that collection already, as the collection page's does (spec 123 decision 6, spec 113 decision 9).
  #
  # @return [String] plain text, for the view to escape
  def page_title
    title = CGI.unescapeHTML(String.new(content_for(:title).to_s)).presence || "Wyrm's Hoard" # content_for stored it escaped
    return title unless collection_page? && Current.account.shared? && !title.start_with?("#{collection_name} · ")

    title.sub(/ · Wyrm's Hoard\z/, " · Household · Wyrm's Hoard")
  end

  # Whether the layout draws the collection switch: households show, on a signed-in page that reads or writes the working
  # collection and has a header, which a focused page hasn't (spec 113 decisions 1 and 2). At most the one query of
  # `Current.households_show?`, and none for a page of no collection.
  #
  # @return [Boolean]
  def collection_switch? = collection_page? && !content_for?(:focused) && Current.households_show?

  # The address the switch posts as the page it is on: the page's own for a GET, else the one the browser came from,
  # which is the form's page when a refused write redrew it (spec 123, Interface Contracts). The landing trusts neither
  # (`CollectionLanding`): it follows no address of another host.
  #
  # @return [String] a path, or whatever another host's `Referer` held
  def switch_return_to
    return request.fullpath if request.get? || request.head?

    request.referer.to_s.delete_prefix(request.base_url)
  end

  # One id per error message ("email_address-error", "email_address-error-2", …), so a
  # control can reference every message under it without repeating an id on the page.
  def field_error_ids(id, messages)
    messages.each_index.map { |index| index.zero? ? id : "#{id}-#{index + 1}" }
  end

  # The aria-describedby value for a control: its error message ids, or nil when it's valid.
  def field_error_describedby(id, messages)
    field_error_ids(id, messages).join(" ").presence
  end

  private
    # A signed-in page of a controller that reads or writes a collection (spec 123 decision 5).
    def collection_page? = collector? && !!controller.try(:acts_on_collection?)
end

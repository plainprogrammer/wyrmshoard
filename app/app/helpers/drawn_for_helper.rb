# What says which collection a page was drawn for (spec 123 decision 7), so that `DrawnForCollection` can refuse it once
# the session works in the other: a `kind` field on every form that writes, and the export link's `kind`. A view does
# nothing for a form; a link to the export is {#collection_export_link}, never the route's path (a spec holds views to
# that).
module DrawnForHelper
  # The hidden field a form of a collection's page carries. `form_with`, `form_tag` and `button_to` add it themselves
  # (see the private `token_tag`), so only a form written by hand calls this.
  #
  # @return [ActiveSupport::SafeBuffer] empty for a visitor and for a page of a controller that acts on no collection
  def drawn_for_tag
    return "".html_safe unless controller.try(:acts_on_collection?) && Current.user

    hidden_field_tag(:kind, Current.account.kind, id: nil, autocomplete: "off")
  end

  # The export link's address, of the collection the page is drawn for. Every page with the account menu has it, those of
  # no collection too, so it always says which. Needs a signed-in request.
  #
  # @return [String]
  def collection_export_link = collection_export_path(kind: Current.account.kind)

  private
    # Action View asks this for the token of every form that isn't a GET, with forgery protection off too, which is what
    # puts the field on each of them with nothing to remember in a view. `super` is a plain String when protection is off,
    # so the two are joined as safe HTML: `+` would escape the field, in the tests alone. The switch's own form is left
    # out: the `kind` it posts is where to go, not what it was drawn for.
    def token_tag(token = nil, form_options: {})
      return super if form_options[:action] == working_collection_path

      safe_join([ super, drawn_for_tag ])
    end
end

class ApplicationController < ActionController::Base
  include FirstRun
  include Authentication
  include DrawnForCollection # after Authentication: it asks who is signed in (spec 123 decision 7)
  include KeepsEntryCount
  include CardContext
  include HouseholdRemovalNotice
  include WorkingCollectionNotice

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private
    # The browser only prefetched this page: nobody saw it (spec 006 AC-1.10, spec 023 decision 4).
    def prefetch?
      %w[Sec-Purpose X-Sec-Purpose X-Moz Purpose].any? { |header| request.headers[header].to_s.include?("prefetch") }
    end

    # A full page drawn for a `GET` the person's browser sends to show it, so a notice said once may be used up by it (spec
    # 122 decision 7): not a `HEAD`, a prefetch, a Turbo frame's request or a form's answer.
    def page_shown_to_the_person? = request.get? && !request.head? && !prefetch? && !turbo_frame_request?
end

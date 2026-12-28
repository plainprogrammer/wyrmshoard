# Answers that state no run time. Rails states each request's in `X-Runtime`, and a request that finds nothing, or is
# over a limit, does less work than one that is accepted, so where the answers must tell nothing apart the header says
# `0` (spec 175 AC-4.7, as spec 126 AC-4.10 asks of password reset). A controller includes it and calls `untimed`.
module UntimedAnswers
  extend ActiveSupport::Concern

  class_methods do
    # States no run time on the requests the options name, whatever answers them, and answers a refused forgery token
    # itself for them, with Rails' own page for it. Call it once in a controller. Other requests are as they were.
    #
    # @param options [Hash] a `before_action`'s `only:`, `except:`, `if:` and `unless:`; none means every request
    # @return [void]
    def untimed(**options)
      # Prepended, so the gates that answer before the action say nothing either; `Rack::Runtime` keeps a header that
      # is already set.
      prepend_before_action(**options) do
        @untimed = true
        response.headers["x-runtime"] = "0"
      end
      # Left to raise, a refused forgery token would be answered past that header.
      rescue_from ActionController::InvalidAuthenticityToken do |error|
        raise error unless @untimed

        render file: Rails.public_path.join("422.html"), status: :unprocessable_content, layout: false
      end
    end
  end
end

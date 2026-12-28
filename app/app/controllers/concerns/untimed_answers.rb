# Answers that state no run time. Rails states each request's in `X-Runtime`, and a request that finds nothing, or is
# over a limit, does less work than one that is accepted, so where the answers must tell nothing apart the header says
# `0` (spec 175 AC-4.7, as spec 126 AC-4.10 asks of password reset). A controller includes it and calls `untimed`.
module UntimedAnswers
  extend ActiveSupport::Concern

  class_methods do
    # States no run time on the requests the options name, whatever answers them, and answers a refused forgery token
    # and a submission missing its parameters itself for them, with Rails' own pages. Call it once in a controller.
    # Other requests are as they were.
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
      # Left to raise, these would be answered past that header.
      rescue_from ActionController::InvalidAuthenticityToken, ActionController::ParameterMissing do |error|
        raise error unless @untimed

        status = ActionDispatch::ExceptionWrapper.status_code_for_exception(error.class.name)
        render file: Rails.public_path.join("#{status}.html"), status:, layout: false
      end
    end
  end
end

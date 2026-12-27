require "rails_helper"

# Spec 102 AC-3.1: a smoke guard that signing in and the health check answer the same with the mode on and off. What the
# mode does change has its own examples beside each feature (spec 119's price history, spec 162's plan pages).
RSpec.describe "Hosted mode", type: :request do
  before { create(:user) }

  in_both_hosted_modes do |hosted|
    it "serves the sign-in page and the health check (hosted: #{hosted})", :aggregate_failures do
      expect(Hosted.on?).to be(hosted)

      get new_session_path
      expect(response).to have_http_status(:ok)

      get rails_health_check_path
      expect(response).to have_http_status(:ok)
    end
  end
end

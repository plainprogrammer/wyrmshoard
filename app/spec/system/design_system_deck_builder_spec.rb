require "rails_helper"

# Spec 164: the deck builder's CSS, proved in headless Firefox before any view exists (#348 and #260 onward build the views).
RSpec.describe "Design system: the deck builder", type: :system do
  include DesignSystemProbe
  include DeckBuilderMarkup

  let(:user) { create(:user) }

  before do
    system_sign_in_as(user)
    visit locations_path
  end

  describe "the host" do
    it "puts a build screen into the page at exactly the viewport asked", :aggregate_failures do
      in_build(639, 360, main: "<p>zones</p>", bar: %(<div class="c-buildbar">bar</div>)) do
        expect(evaluate("return document.querySelector('main').nextElementSibling.className")).to eq("c-buildbar")
        expect(evaluate("return document.body.classList.contains('c-shell--build')")).to be(true)
      end
    end
  end
end

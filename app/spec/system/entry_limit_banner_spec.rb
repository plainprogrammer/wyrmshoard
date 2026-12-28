require "rails_helper"

# Spec 174 AC-1.7: the banner with a count of six digits on a phone, in both themes, in a household whose pages also draw
# the collection switch. Firefox won't open a window narrower than 500px, so each width is a frame.
RSpec.describe "The banner of a household past its plan's limit on a phone", :hosted, type: :system do
  include DesignSystemProbe

  let(:owner) { create(:user, name: "Ada") }

  def sentence
    "The household has 123,456 different printings. The Free plan includes 500, so no new printing can be added. " \
      "Everything already here can still be viewed, edited, moved and exported. Remove some, or ask whoever runs this site " \
      "for a larger plan."
  end

  # Whether the notice lies inside the page's width, and whether it shows all of its text.
  def whole_notice
    evaluate(<<~JS)
      const notice = document.getElementById("entry_limit"), rect = notice.getBoundingClientRect()
      return [ rect.left >= 0 && rect.right <= document.documentElement.clientWidth,
               notice.scrollWidth <= notice.clientWidth && notice.scrollHeight <= notice.clientHeight ]
    JS
  end

  before do
    join_household(create(:user, name: "Sam"), of: owner)
    create(:lot, account: owner.account)
    owner.membership.reload.household.update_columns(entry_count: 123_456)
    system_sign_in_as(owner)
  end

  [ 360, 375 ].product(%w[light dark]).each do |width, name|
    it "can be read whole at #{width}px in the #{name} theme, covering nothing", :aggregate_failures do
      expect(open_in_viewport_frame(collection_path, viewport: width, ready: "#entry_limit")).to eq(width)

      within_narrow_frame do
        theme(name)

        expect(page).to have_css("#entry_limit", text: sentence, exact_text: true)
        expect(page_fits_sideways?).to be(true)
        expect(whole_notice).to eq([ true, true ])
        expect(computed("#entry_limit", "background-color")).to eq([ token("--surface-raised") ])
        [ ".c-appbar", ".c-scope", "#entry_limit", "main" ].map { box(it) }.each_cons(2) do |above, below|
          expect(above["bottom"]).to be <= below["top"] + 0.5
        end
      end
    end
  end
end

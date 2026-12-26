require "rails_helper"

# Spec 148: what a user's name and a household's name are trimmed of and refused for, one rule for both.
RSpec.describe DisplayName, type: :model do
  def normalised(text) = described_class.normalise(text)
  def fault(text) = described_class.fault(normalised(text))
  def codes(text) = text.codepoints.map { format("U+%04X", it) }.join(" ")

  describe ".normalise" do
    it "removes white space and U+0000 from both ends, and keeps what is inside (AC-1.1)", :aggregate_failures do
      expect(normalised("\u00A0Ada\u3000")).to eq("Ada")
      expect(normalised("\u0000 \t\nAda Lovelace\u2028\u0085 ")).to eq("Ada Lovelace")
      expect(normalised("A\u00A0da")).to eq("A\u00A0da")
    end

    it "removes a zero-width space, a word joiner and U+FEFF from both ends, among spaces too (AC-4.1)", :aggregate_failures do
      expect([ "\u200BAda", "Ada\u2060", "\uFEFFAda\uFEFF", " \u200B \u2060Ada\u00A0\uFEFF " ].map { normalised(it) }).to all(eq("Ada"))
    end

    it "keeps those three between visible characters, and the joiners at an end (AC-4.2, decision 3)", :aggregate_failures do
      [ "A\u200Bd\u2060a\uFEFF!", "Ada\u200D", "Ada\u200C" ].each { expect(normalised(it)).to eq(it) }
    end
  end

  describe ".fault" do
    # The embeddings and overrides (U+202A to U+202E) and the isolates (U+2066 to U+2069).
    let(:direction_controls) { [ *0x202A..0x202E, *0x2066..0x2069 ].map { [ it ].pack("U") } }

    it "is :blank for a name that shows nothing (AC-2.1)" do
      unseen = [ "", " \u00A0", "\u200B", "\u200C", "\u200D", "\u00AD", "\u180E", "\u200E", "\u3164", "\u115F", "\u034F", "\uFE0F",
                 "\u{E0020}", "\u2800", "\u0001", "\u200B \u3164\u2800" ]

      expect(unseen.reject { fault(it) == :blank }.map { codes(it) }).to eq([])
    end

    it "accepts a name that shows something, invisible characters and all, as typed (AC-2.3)" do
      seen = [ "Ada", "\u{1F468}\u200D\u{1F4BB}", "Ada \u2764\uFE0F", "Ada \u{1F3F4}\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}",
               "\u0645\u06CC\u200C\u062E\u0648\u0627\u0647\u0645" ]

      expect(seen.reject { fault(it).nil? && normalised(it) == it }.map { codes(it) }).to eq([])
    end

    it "is :control for a control character left inside (AC-3.1)" do
      expect([ "A\u0000da", "A\u0007da", "A\tda", "Ada\u0007" ].map { fault(it) }).to all(eq(:control))
    end

    it "is :direction for a direction control anywhere in a name that shows something (AC-5.1)" do
      names = direction_controls.flat_map { [ "#{it}Ada", "A#{it}da", "Ada#{it}" ] }

      expect(names.reject { fault(it) == :direction }.map { codes(it) }).to eq([])
    end

    it "accepts the three direction marks, which reorder nothing after the name (AC-5.3)", :aggregate_failures do
      [ "Ada\u200E", "A\u200Fda", "\u061CAda" ].each { expect([ fault(it), normalised(it) ]).to eq([ nil, it ]) }
    end

    it "is :too_long past 100 characters, counted after the ends are removed (AC-1.2)", :aggregate_failures do
      expect(fault("\u3000#{"a" * 100}\u00A0")).to be_nil
      expect(fault("a" * 101)).to eq(:too_long)
    end
  end

  describe "on a user and a household (decision 1)" do
    def errors_of(record) = record.tap(&:validate).errors.messages_for(:name)

    {
      "\u200B" => [ "can't be blank", "Enter a name." ],
      "A\u0007da" => [ "can't contain control characters", "A name can't contain control characters." ],
      "a" * 101 => [ "is too long (maximum is 100 characters)", "A name can be at most 100 characters." ],
      "Ada\u202E" => [ "can't contain hidden text direction characters. Type it again rather than pasting.", "A name can't contain hidden text direction characters. Type it again rather than pasting." ]
    }.each do |name, (users, households)|
      it "refuses #{name.first(10).inspect} on each, in its own words", :aggregate_failures do
        expect(errors_of(build(:user, name:))).to eq([ users ])
        expect(errors_of(build(:household, name:))).to eq([ households ])
      end
    end

    it "trims a name of each as it is assigned" do
      expect([ build(:user, name: "\u3000Ada\u00A0").name, build(:household, name: "\u3000Ada\u00A0").name ]).to eq([ "Ada", "Ada" ])
    end

    it "refuses a new record that was given no name at all (AC-2.4)", :aggregate_failures do
      expect(errors_of(User.new)).to eq([ "can't be blank" ])
      expect(errors_of(Household.new)).to eq([ "Enter a name." ])
    end

    it "judges a saved record only when its name changes (decision 8)", :aggregate_failures do
      user = store_name(create(:user), "\u3164")
      household = store_name(user.membership.household, "\u3164")

      expect([ User.find(user.id), Household.find(household.id) ].map(&:valid?)).to eq([ true, true ])
      expect([ User.find(user.id).update(name: "\u2800"), Household.find(household.id).update(name: "\u2800") ]).to eq([ false, false ])
    end
  end
end

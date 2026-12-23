require "rails_helper"
require "rspec/core/sandbox"

# Spec 102 AC-2.1 to AC-2.3: the :hosted and hosted: false metadata and the in_both_hosted_modes macro
# (spec/support/hosted.rb). Examples that must fail or define groups on purpose run in RSpec's sandbox, which has a
# configuration of its own, so the support file is loaded into it again.
RSpec.describe HostedModeSupport do
  def sandboxed
    RSpec::Core::Sandbox.sandboxed do |_config|
      load Rails.root.join("spec/support/hosted.rb")
      yield
    end
  end

  describe "the :hosted metadata (AC-2.1)" do
    it "turns hosted mode on for the example", :hosted do
      expect(Hosted.on?).to be(true)
    end

    it "leaves it off for an example without the tag" do
      expect(Hosted.on?).to be(false)
    end

    it "restores the previous value after an example, also when it fails", :aggregate_failures do
      seen = nil
      sandboxed do
        group = RSpec.describe("a failing example", :hosted) do
          it("fails while hosted") do
            seen = Hosted.on?
            expect(seen).to be(true)
            raise "this example fails on purpose"
          end
        end
        group.run(RSpec::Core::NullReporter)
      end
      expect(seen).to be(true)
      expect(Hosted.on?).to be(false)
    end
  end

  describe "hosted: false (AC-2.2)", :hosted do
    it "is on in a group tagged :hosted" do
      expect(Hosted.on?).to be(true)
    end

    it "turns it off for the example", hosted: false do
      expect(Hosted.on?).to be(false)
    end

    it "turns it off for an example that starts with the mode on, and restores it after", :aggregate_failures, :hosted do
      seen = nil
      sandboxed do
        RSpec.describe("an example tagged off") do
          it("sees the mode off", hosted: false) do
            seen = Hosted.on?
            expect(seen).to be(false)
          end
        end.run(RSpec::Core::NullReporter)
      end
      expect(seen).to be(false)
      expect(Hosted.on?).to be(true)
    end
  end

  describe ".in_both_hosted_modes (AC-2.3)" do
    in_both_hosted_modes do |hosted|
      it "yields the mode and sets Hosted.on? to match it", :aggregate_failures do
        expect(hosted).to be(true).or be(false)
        expect(Hosted.on?).to be(hosted)
      end
    end

    it "defines its block in a context for each mode, hosted first, yielding the mode", :aggregate_failures do
      yielded = []
      group = nil
      sandboxed do
        group = RSpec.describe("a table of modes") { in_both_hosted_modes { |hosted| yielded << hosted } }
      end
      expect(group.children.map(&:description)).to eq([ "when hosted", "when not hosted" ])
      expect(yielded).to eq([ true, false ])
    end
  end
end

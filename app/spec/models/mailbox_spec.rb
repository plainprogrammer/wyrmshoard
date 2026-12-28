require "rails_helper"

RSpec.describe Mailbox, type: :model do
  describe ".one?" do
    it "reads one mailbox" do
      expect(described_class.one?("ann@example.test")).to be(true)
    end

    [ "a,b@c.example", "g:a@b.example;", "nobody", "", nil ].each do |address|
      it "reads #{address.inspect} as not one mailbox" do
        expect(described_class.one?(address)).to be(false)
      end
    end
  end

  describe ".plain?" do
    [ "ann@example.test", "ann+cards@example.test", "ann.smith@example.test", "ann@mail.example.test",
      "ann@xn--exmple-cua.test" ].each do |address|
      it "reads #{address.inspect} as plainly written" do
        expect(described_class.plain?(address)).to be(true)
      end
    end

    [ "x<ann@example.test>", "<ann@example.test>", "ann(1)@example.test", '"ann"@example.test', "ann@example.test,",
      "=?utf-8?q?ann?=@example.test", 'a\\b@example.test', "a,b@c.example", "", nil,
      # Outside ASCII (spec 175 decision 16): a letter in either part, an invisible character, a space of another script.
      "jos\u00e9@example.test", "ann@ex\u00e4mple.test", "an\u200bn@example.test", "ann\u00a0@example.test" ].each do |address|
      it "reads #{address.inspect} as not plainly written" do
        expect(described_class.plain?(address)).to be(false)
      end
    end
  end
end

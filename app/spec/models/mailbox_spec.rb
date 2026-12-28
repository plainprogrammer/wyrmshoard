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
    [ "ann@example.test", "ann+cards@example.test", "ann.smith@example.test", "ann@mail.example.test" ].each do |address|
      it "reads #{address.inspect} as plainly written" do
        expect(described_class.plain?(address)).to be(true)
      end
    end

    [ "x<ann@example.test>", "<ann@example.test>", "ann(1)@example.test", '"ann"@example.test', "ann@example.test,",
      "=?utf-8?q?ann?=@example.test", 'a\\b@example.test', "a,b@c.example", "", nil ].each do |address|
      it "reads #{address.inspect} as not plainly written" do
        expect(described_class.plain?(address)).to be(false)
      end
    end
  end
end

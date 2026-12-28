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
end

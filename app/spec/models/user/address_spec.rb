require "rails_helper"

# Spec 175 decision 16: an address is taken only when written plainly, asked where it is made or changed.
RSpec.describe User, "address", type: :model do # rubocop:disable RSpec/DescribeMethod -- it describes a rule, not a method
  let(:message) { "must look like name@example.com" }

  def errors_for(address) = build(:user, email_address: address).tap(&:validate).errors[:email_address]

  it "takes a plainly written address" do
    expect(errors_for("ann+cards@mail.example.test")).to be_empty
  end

  it "refuses another writing with the message of a malformed address, once", :aggregate_failures do
    [ "x<ann@example.test>", "ann(1)@example.test", '"ann"@example.test', "no-at-sign" ].each do |address|
      expect(errors_for(address)).to eq([ message ]), address
    end
  end

  it "adds nothing to another refusal of the same address" do
    create(:user).update_column(:email_address, "x<ann@example.test>")

    expect(errors_for("x<ann@example.test>")).to eq([ "is already used" ])
  end

  it "asks only when the address changes, of one outside ASCII too", :aggregate_failures do
    user = create(:user)
    user.update_column(:email_address, "jos\u00e9@example.test")

    user.reload.name = "Jos\u00e9"
    expect(user).to be_valid

    user.email_address = "ren\u00e9@example.test"
    expect(user.tap(&:validate).errors[:email_address]).to eq([ message ])
  end

  it "asks only when the address changes", :aggregate_failures do
    user = create(:user)
    user.update_column(:email_address, "x<ann@example.test>")

    user.reload.assign_attributes(name: "Ann", email_address: "x<ann@example.test>")
    expect(user).to be_valid

    user.email_address = "y<ann@example.test>"
    expect(user.tap(&:validate).errors[:email_address]).to eq([ message ])
  end

  it "refuses the operator command making a user", :aggregate_failures do
    expect { User::Command.call(email: "x<ann@example.test>", password: "a long enough secret") }
      .to raise_error(ActiveRecord::RecordInvalid, /#{Regexp.escape(message)}/)
    expect([ described_class.count, Account.count, Household.count ]).to eq([ 0, 0, 0 ])
  end
end

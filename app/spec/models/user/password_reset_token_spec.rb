require "rails_helper"

# The token a password reset link carries (spec 126 decision 3): User's `generates_token_for :password_reset`, read back
# through PasswordReset.user_for.
RSpec.describe User, "password reset token", type: :model do # rubocop:disable RSpec/DescribeMethod -- it describes a token, not a method
  let(:user) { create(:user, email_address: "rosalind.finch@moonhollow.example") }
  let(:token) { user.generate_token_for(:password_reset) }

  def found(with = token) = PasswordReset.user_for(with)

  it "finds the user for 30 minutes (spec 126 AC-2.5)", :aggregate_failures do
    freeze_time
    token
    travel 29.minutes
    expect(found).to eq(user)

    travel 2.minutes
    expect(found).to be_nil
  end

  it "dies with the password (AC-2.5)", :aggregate_failures do
    token

    expect { user.update!(password: "another horse battery") }.to change { found }.from(user).to(nil)
  end

  it "dies with the email address (AC-2.5)" do
    token

    expect { user.update!(email_address: "rosalind@elsewhere.example") }.to change { found }.from(user).to(nil)
  end

  it "dies with the user (AC-2.5)" do
    token
    user.destroy!

    expect(found).to be_nil
  end

  it "outlives a change of name" do
    token
    user.update!(name: "Rosalind")

    expect(found).to eq(user)
  end

  it "is refused when altered or empty", :aggregate_failures do
    altered = token.sub(/\h\z/) { it == "0" ? "1" : "0" }

    expect([ altered == token, found(altered), found("junk") ]).to eq([ false, nil, nil ])
    expect(count_queries { expect(found("")).to be_nil }).to eq(0)
  end

  it "replaces Rails' own reset token", :aggregate_failures do
    expect(described_class.new).not_to respond_to(:password_reset_token)
    expect(described_class).not_to respond_to(:find_by_password_reset_token)
  end

  it "holds no address in what can be read (AC-2.9)", :aggregate_failures do
    readable = token.split("--").first.tr("-_", "+/").unpack1("m")

    expect(JSON.parse(readable).dig("_rails", "data").first).to eq(user.id)
    [ user.email_address, "rosalind.finch", "moonhollow" ].each do |part|
      expect(readable).not_to include(part), part
    end
  end
end

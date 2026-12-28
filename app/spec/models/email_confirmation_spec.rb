require "rails_helper"

# Confirming a new account's address (spec 175): when it is on, when its mail can be sent, and the link's token.
RSpec.describe EmailConfirmation, type: :model do
  in_both_hosted_modes do |hosted|
    it "is on only when hosted" do
      expect(described_class.on?).to eq(hosted)
    end
  end

  describe "whether it can be sent" do
    def answers = [ described_class.can_send?, described_class.blocked? ]

    it "can send only when hosted with mail and an address: both", :hosted, :password_reset do
      expect(answers).to eq([ true, false ])
    end

    it "can send only when hosted with mail and an address: hosted without them", :hosted do
      expect(answers).to eq([ false, true ])
    end

    it "can send only when hosted with mail and an address: not hosted", :password_reset do
      expect(answers).to eq([ false, false ])
    end

    it "can send only when hosted with mail and an address: neither" do
      expect(answers).to eq([ false, false ])
    end
  end

  describe ".user_for" do
    let!(:user) { create(:user, :unconfirmed, email_address: "ann@example.test") }
    let!(:token) { user.generate_token_for(:email_confirmation) }

    def found(with = token) = described_class.user_for(with)

    it "finds a waiting user by a live token" do
      expect(found).to eq(user)
    end

    it "finds them up to the last second of the link's 24 hours" do
      travel 24.hours - 1.second
      expect(found).to eq(user)
    end

    describe "refuses a token that is dead" do
      it "24 hours and a second later" do
        travel 24.hours + 1.second
        expect(found).to be_nil
      end

      it "after confirm!" do
        user.confirm!
        expect(found).to be_nil
      end

      it "after a password change" do
        User.find(user.id).update!(password: "another long secret")
        expect(found).to be_nil
      end

      it "after an address change" do
        User.find(user.id).update!(email_address: "other@example.test")
        expect(found).to be_nil
      end

      it "after destroy" do
        User.find(user.id).destroy!
        expect(found).to be_nil
      end

      it "altered" do
        expect(found("#{token}x")).to be_nil
      end

      it "empty, with no query", :aggregate_failures do
        expect(count_queries { expect(found("")).to be_nil }).to eq(0)
      end

      it "that is a password reset token" do
        expect(found(user.generate_token_for(:password_reset))).to be_nil
      end

      it "of a user who is confirmed" do
        confirmed = create(:user)
        expect(found(confirmed.generate_token_for(:email_confirmation))).to be_nil
      end
    end

    it "gives a confirmation token that finds no user as a reset token" do
      expect(PasswordReset.user_for(token)).to be_nil
    end
  end

  describe ".link_for", :password_reset do
    it "builds the link from the instance's address" do
      expect(described_class.link_for("a-token")).to eq("https://hoard.example.org/email_confirmation/edit#token=a-token")
    end
  end

  describe ".token_in" do
    it "reads a pasted link as a reset link is read" do
      expect(described_class.token_in(" <https://hoard.example.org/email_confirmation/edit#token=a%2Db> ")).to eq("a-b")
    end
  end

  describe "User#confirm!" do
    it "confirm! is idempotent", :aggregate_failures do
      user = create(:user, :unconfirmed)

      expect(user).to be_unconfirmed
      expect { 2.times { user.confirm! } }.not_to raise_error
      expect(user).not_to be_unconfirmed
      expect(user).not_to be_changed
      expect(User.find(user.id).unconfirmed_since).to be_nil
    end

    it "writes nothing for a confirmed user" do
      user = create(:user)

      expect(write_statements_to("users") { user.confirm! }).to eq([])
    end

    it "confirms a user who fails another validation" do
      user = create(:user, :unconfirmed)
      user.update_column(:email_address, "nobody")

      user.confirm!

      expect(User.find(user.id)).not_to be_unconfirmed
    end
  end
end

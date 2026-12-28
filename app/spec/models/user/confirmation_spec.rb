require "rails_helper"

# A waiting account and the writes that make or confirm one (spec 175 decisions 2, 11, 12 and 13).
RSpec.describe User, "confirmation", type: :model do # rubocop:disable RSpec/DescribeMethod -- it describes a mark, not a method
  let!(:user) { create(:user, :unconfirmed) }

  def stored = described_class.find(user.id)

  describe "#held_back?" do
    in_both_hosted_modes do |hosted|
      it "is true for a waiting user only while confirmation is on", :aggregate_failures do
        expect(user.held_back?).to eq(hosted)
        expect(create(:user).held_back?).to be(false)
      end
    end
  end

  describe "#start_session" do
    it "start_session makes no session for a waiting user while confirmation is on", :aggregate_failures, :hosted do
      expect { expect(user.start_session).to be_nil }.not_to change(Session, :count)
      expect(stored).to be_unconfirmed
    end

    # Written on the raw connection, as another process's write is: Active Record hears nothing of it.
    it "start_session reads the mark past the query cache", :hosted do
      described_class.cache do
        described_class.where(id: user.id).pick(:password_digest, :unconfirmed_since)
        described_class.connection.raw_connection.execute("UPDATE users SET unconfirmed_since = NULL WHERE id = ?", [ user.id ])

        expect(user.start_session).to be_persisted
      end
    end

    it "start_session confirms a waiting user with confirmation off", :aggregate_failures do
      expect { expect(user.start_session).to be_persisted }.to change { user.sessions.count }.by(1)
      expect(user).not_to be_unconfirmed
      expect(stored).not_to be_unconfirmed
    end

    it "makes a session for a user with no mark while confirmation is on", :hosted do
      expect(create(:user).start_session).to be_persisted
    end
  end

  in_both_hosted_modes do
    it "a reset confirms", :aggregate_failures do
      change = PasswordReset::Change.new(token: user.generate_token_for(:password_reset),
        password: "another long secret", password_confirmation: "another long secret")

      expect(change.save).to eq(:changed)
      expect(stored).not_to be_unconfirmed
    end

    it "the operator command confirms", :aggregate_failures do
      confirmed, created = User::Command.call(email: user.email_address, password: "another long secret")

      expect(created).to be(false)
      expect(confirmed).not_to be_unconfirmed
      expect(stored).not_to be_unconfirmed
    end

    it "the operator command makes a confirmed user for a new address" do
      made, = User::Command.call(email: "new@example.test", password: "another long secret")

      expect(described_class.find(made.id)).not_to be_unconfirmed
    end
  end
end

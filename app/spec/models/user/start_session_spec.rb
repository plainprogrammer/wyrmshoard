require "rails_helper"

RSpec.describe User, "#start_session" do
  let(:user) { create(:user) }

  # Written on the raw connection, as another process's write is: Active Record hears nothing of it.
  def change_the_password_elsewhere
    digest = BCrypt::Password.create("the other password", cost: BCrypt::Engine::MIN_COST).to_s
    User.connection.raw_connection.execute("UPDATE users SET password_digest = ? WHERE id = ?", [ digest, user.id ])
  end

  it "makes a session while the stored password is the one this object read", :aggregate_failures do
    expect { expect(user.start_session).to be_persisted }.to change { user.sessions.count }.by(1)
  end

  it "makes none, and returns nil, once the password has changed", :aggregate_failures do
    change_the_password_elsewhere
    expect { expect(user.start_session).to be_nil }.not_to change(Session, :count)
  end

  it "makes none once the user is gone", :aggregate_failures do
    described_class.find(user.id).destroy!
    expect { expect(user.start_session).to be_nil }.not_to change(Session, :count)
  end

  it "reads the stored password past the query cache" do
    described_class.cache do
      described_class.where(id: user.id).pick(:password_digest)
      change_the_password_elsewhere

      expect(user.start_session).to be_nil
    end
  end

  # The guard holds only if no other writer can commit between the read and the insert.
  describe "the write", :backup, :committed do
    it "reads the password and inserts the session in one write transaction", :aggregate_failures do
      statements = []
      record = ->(*, payload) { statements << payload[:sql] }
      subject = user # made here, after the committed context has emptied the database

      ActiveSupport::Notifications.subscribed(record, "sql.active_record") { subject.start_session }

      steps = [ /\Abegin immediate/i, /\ASELECT "users"."password_digest"/, /\AINSERT INTO "sessions"/, /\Acommit/i ]
      positions = steps.map { |step| statements.index { it.match?(step) } }
      expect(positions).to all(be_present)
      expect(positions).to eq(positions.sort)
      expect([ statements.grep(/\Abegin/i).size, statements.grep(/\Acommit/i).size ]).to eq([ 1, 1 ])
    end
  end
end

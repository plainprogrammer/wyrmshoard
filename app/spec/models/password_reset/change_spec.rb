require "rails_helper"

# Setting a new password with a reset token (spec 126 FR-2).
RSpec.describe PasswordReset::Change do
  let(:user) { create(:user, email_address: "ann@example.test") }
  let(:new_password) { "a brand new passphrase" }
  let(:token) { user.generate_token_for(:password_reset) }

  def change(entered = token, password: new_password, confirmation: password)
    described_class.new(token: entered, password:, password_confirmation: confirmation)
  end

  def signs_in?(password) = User.authenticate_by(email_address: User.find(user.id).email_address, password:).present?

  it "changes the password and ends every session", :aggregate_failures do
    2.times { user.sessions.create! }
    other = create(:user).sessions.create!
    subject = change(" <https://hoard.example.org/password_reset/edit#token=#{token}> ")

    expect([ subject.save, subject.token ]).to eq([ :changed, token ])
    expect(signs_in?(new_password)).to be(true)
    expect(signs_in?(AuthenticationHelpers::PASSWORD)).to be(false)
    expect(Session.where(user_id: user.id)).to be_empty
    expect(Session.where(id: other.id)).to exist
  end

  describe "a password that can't be set" do
    # What was entered, as [password, confirmation], and the messages it gets.
    let(:refused) do
      short = [ "Password must be at least 12 characters" ]
      mismatch = [ "Password confirmation doesn't match Password" ]
      {
        [ "elevenchars", "elevenchars" ] => short,
        [ "", "" ] => short,
        [ " " * 14, " " * 14 ] => short,
        [ nil, nil ] => short,
        [ [ new_password ], new_password ] => short,
        [ "x" * 73, "x" * 73 ] => [ "Password is too long" ],
        [ new_password, nil ] => mismatch,
        [ new_password, "" ] => mismatch,
        [ new_password, [ new_password ] ] => mismatch,
        [ new_password, "another passphrase" ] => mismatch
      }
    end

    def messages_of(user) = %i[password password_confirmation].flat_map { user.errors.full_messages_for(it) }

    it "refuses a short, blank, missing, too long or unconfirmed password and keeps the link live", :aggregate_failures do
      user.sessions.create!

      refused.each do |entered, messages|
        subject = change(password: entered.first, confirmation: entered.last)

        expect(subject.save).to eq(:invalid), entered.inspect
        expect(messages_of(subject.user)).to eq(messages), entered.inspect
      end
      expect(signs_in?(AuthenticationHelpers::PASSWORD)).to be(true)
      expect(Session.where(user_id: user.id).count).to eq(1)
      expect(PasswordReset.user_for(token)).to eq(user)
    end
  end

  describe "refuses a dead link without hashing" do
    def expect_dead(entered)
      allow(BCrypt::Password).to receive(:create).and_call_original
      before = User.where(id: user.id).pick(:password_digest)

      expect(change(entered).save).to eq(:dead_link)
      expect(BCrypt::Password).not_to have_received(:create)
      expect(User.where(id: user.id).pick(:password_digest)).to eq(before)
    end

    it "when it has expired", :aggregate_failures do
      token
      travel PasswordReset::LIFETIME + 1.second

      expect_dead(token)
    end

    it "when it was altered", :aggregate_failures do
      expect_dead(token.sub(/.\z/) { it == "0" ? "1" : "0" })
    end

    it "when it is empty or no string", :aggregate_failures do
      [ "", nil, [ token ] ].each { expect_dead(it) }
    end

    it "when it was used", :aggregate_failures do
      expect(change.save).to eq(:changed)

      expect_dead(token)
    end

    it "when the user was deleted", :aggregate_failures do
      token
      user.destroy!

      expect_dead(token)
    end

    it "when the email address changed", :aggregate_failures do
      token
      user.update!(email_address: "ann.new@example.test")

      expect_dead(token)
    end

    it "when the password changed another way", :aggregate_failures do
      token
      user.update!(password: "set by an admin since")

      expect_dead(token)
    end
  end

  # The other change is written on the raw connection, as another process's is: Active Record hears nothing of it, so the
  # query cache a request runs under still holds the user as first read.
  it "a password change that lands while the new one is hashed wins", :aggregate_failures do
    session = user.sessions.create!
    other_digest = BCrypt::Password.create("the other password", cost: BCrypt::Engine::MIN_COST).to_s
    token
    allow(BCrypt::Password).to receive(:create).and_wrap_original do |create, *args, **options|
      User.connection.raw_connection.execute("UPDATE users SET password_digest = ? WHERE id = ?", [ other_digest, user.id ])
      create.call(*args, **options)
    end

    result = User.cache { change.save }

    expect(result).to eq(:dead_link)
    expect(User.where(id: user.id).pick(:password_digest)).to eq(other_digest)
    expect(Session.where(id: session.id)).to exist
  end

  describe "the write", :backup, :committed do
    # Runs the block, noting each statement's SQL and, at each hash, whether a transaction was open.
    def events_of
      events = []
      allow(BCrypt::Password).to receive(:create).and_wrap_original do |create, *args, **options|
        events << "hash, in a transaction: #{User.connection.transaction_open?}"
        create.call(*args, **options)
      end
      record = ->(*, payload) { events << payload[:sql] }
      ActiveSupport::Notifications.subscribed(record, "sql.active_record") { yield }
      events
    end

    def positions(events, *steps) = steps.map { |step| events.index { it.match?(step) } }

    # AC-4.8: hashing takes long enough that it must not hold the database's one write lock.
    it "writes the digest and ends the sessions in one transaction, hashed before it", :aggregate_failures do
      user.sessions.create!
      subject = change

      events = events_of { expect(subject.save).to eq(:changed) }

      expect(events.grep(/\Ahash/)).to eq([ "hash, in a transaction: false" ])
      expect([ events.grep(/\Abegin/i).size, events.grep(/\Acommit/i).size ]).to eq([ 1, 1 ])
      steps = positions(events, /\Ahash/, /\Abegin/i, /\AUPDATE "users"/, /\ADELETE FROM "sessions"/, /\Acommit/i)
      expect(steps).to all(be_present)
      expect(steps).to eq(steps.sort)
    end
  end
end

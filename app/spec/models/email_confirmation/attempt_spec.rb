require "rails_helper"

RSpec.describe EmailConfirmation::Attempt, :hosted do
  let(:password) { AuthenticationHelpers::PASSWORD }
  let!(:user) { create(:user, :unconfirmed) }
  let(:token) { user.generate_token_for(:email_confirmation) }

  def attempt(sent = token, with: password) = described_class.new(token: sent, password: with)

  def stored = User.find(user.id)

  # Every user the link's lookup gave, in order.
  def looked_up
    found = []
    allow(EmailConfirmation).to receive(:user_for).and_wrap_original do |original, sent|
      original.call(sent).tap { |one| (found << one) && yield(one, found.size) }
    end
    found
  end

  # Every password compared with a digest from here on. The lookup of a token reads a digest's salt, so the comparison
  # itself is watched.
  def checked_passwords
    checked = []
    allow(BCrypt::Password).to receive(:new).and_wrap_original do |build, *args|
      build.call(*args).tap do |digest|
        allow(digest).to receive(:is_password?).and_wrap_original { |compare, sent| (checked << sent) && compare.call(sent) }
      end
    end
    checked
  end

  describe "#save" do
    it "confirms and signs in from the object whose password was checked", :aggregate_failures do
      found = looked_up { }
      submission = attempt

      expect(submission.save).to eq(:confirmed)

      expect(stored).not_to be_unconfirmed
      expect(submission.session).to eq(Session.sole)
      expect(submission.session.user).to equal(found.first)
    end

    it "writes nothing for a wrong password or a dead link", :aggregate_failures do
      before = stored.attributes

      [ "not the password", "", nil, [ password ], { "a" => password } ].each do |sent|
        submission = attempt(with: sent)
        expect(submission.save).to eq(:wrong_password), sent.inspect
        expect([ submission.token, submission.session ]).to eq([ token, nil ])
      end
      [ "#{token}0", "", nil, [ token ] ].each do |sent|
        expect(attempt(sent).save).to eq(:dead_link), sent.inspect
      end

      expect([ stored.attributes, Session.count ]).to eq([ before, 0 ])
    end

    it "reads the token out of a pasted link", :aggregate_failures do
      submission = attempt(" <https://hoard.example.org/email_confirmation/edit#token=#{token}> ")

      expect(submission.token).to eq(token)
      expect(submission.save).to eq(:confirmed)
    end

    it "checks no password for a dead link", :aggregate_failures do
      used = token
      user.confirm!
      live = create(:user, :unconfirmed).generate_token_for(:email_confirmation)
      checked = checked_passwords

      expect(attempt(used).save).to eq(:dead_link)
      expect(checked).to be_empty

      # A live link's password is checked, so the line above could see one.
      expect(attempt(live).save).to eq(:confirmed)
      expect(checked).to eq([ password ])
    end

    it "is dead when the link dies between the check and the write", :aggregate_failures do
      sent = token
      looked_up do |_, count|
        # As another request's statement would, which leaves this one's query cache as it was.
        User.uncached(dirties: false) { User.where(id: user.id).update_all(unconfirmed_since: nil) } if count == 1
      end
      submission = attempt(sent)

      expect(User.cache { submission.save }).to eq(:dead_link)
      expect([ submission.session, Session.count ]).to eq([ nil, 0 ])
    end
  end
end

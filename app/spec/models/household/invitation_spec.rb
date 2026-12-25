require "rails_helper"

# Spec 120 decisions 1 to 5: the household's one invitation code.
RSpec.describe Household::Invitation, type: :model do
  let(:household) { create(:household) }

  def queries
    seen = []
    counter = ->(*, payload) { seen << payload[:sql] unless %w[SCHEMA TRANSACTION].include?(payload[:name]) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    seen
  end

  def debug_sql_log
    io = StringIO.new
    original = ActiveRecord::Base.logger
    ActiveRecord::Base.logger = ActiveSupport::Logger.new(io, level: :debug)
    yield
    io.string
  ensure
    ActiveRecord::Base.logger = original
  end

  describe ".create_or_keep!" do
    it "makes a code of the alphabet that lasts seven days (AC-1.2)", :aggregate_failures do
      freeze_time do
        invitation = described_class.create_or_keep!(household)

        expect(invitation.invitation_code).to match(/\A[0123456789ABCDEFGHJKMNPQRSTVWXYZ]{8}\z/)
        expect(invitation.expires_at).to eq(7.days.from_now)
        expect(invitation.formatted_code).to eq("#{invitation.invitation_code[0, 4]}-#{invitation.invitation_code[4, 4]}")
        expect(household.reload.invitation).to eq(invitation)
      end
    end

    it "keeps a live code and replaces an expired one (AC-1.3, AC-1.4)", :aggregate_failures do
      freeze_time
      first = described_class.create_or_keep!(household)
      expect(first.previously_new_record?).to be(true)

      kept = described_class.create_or_keep!(household)
      expect([ kept, kept.invitation_code, kept.expires_at ]).to eq([ first, first.invitation_code, first.expires_at ])
      expect(kept.previously_new_record?).to be(false)

      travel 7.days # the instant of expiry is already expired
      expect(first).not_to be_live
      replaced = described_class.create_or_keep!(household)
      expect(replaced.invitation_code).not_to eq(first.invitation_code)
      expect(replaced.previously_new_record?).to be(true)
      expect(described_class.where(household:).pluck(:id)).to eq([ replaced.id ])
    end
  end

  describe ".normalize" do
    it "reads what is typed forgivingly (AC-2.4)", :aggregate_failures do
      [ "k7qm 4tob", "K7QM4T0B\n", "K7QM–4T0B", "K7QM 4T0B", "K7QM-4T0B" ].each do |typed|
        expect(described_class.normalize(typed)).to eq("K7QM4T0B"), typed.inspect
      end
      expect(described_class.normalize("oil0-1111")).to eq("01101111")
    end

    it "answers nil for what is not a code, and nothing is looked up", :aggregate_failures do
      [ nil, "", "K7QM4T0", "K7QM4T0BB", "K7QM4TUB" ].each do |typed|
        expect(described_class.normalize(typed)).to be_nil, typed.inspect
        expect(queries { expect(described_class.find_live(typed)).to be_nil }).to be_empty, typed.inspect
      end
    end
  end

  describe ".find_live" do
    it "finds only a live code, whichever household holds it", :aggregate_failures do
      expired = create(:household_invitation, expires_at: 1.second.ago)
      live = create(:household_invitation)

      expect(described_class.find_live(expired.invitation_code)).to be_nil
      expect(described_class.find_live(live.formatted_code.downcase)).to eq(live)
      expect(described_class.live).to contain_exactly(live)
    end
  end

  it "goes with its household", :aggregate_failures do
    user = create(:user)
    own = user.membership.household
    create(:household_invitation, household: own)

    user.destroy!
    expect(Household.exists?(own.id)).to be(false)
    expect(described_class.count).to eq(0)

    bypassed = create(:household_invitation)
    Household.where(id: bypassed.household_id).delete_all # no callback: the database's cascade
    expect(described_class.exists?(bypassed.id)).to be(false)
  end

  it "holds one code per household and one household per code", :aggregate_failures do
    invitation = create(:household_invitation)

    expect { create(:household_invitation, household: invitation.household) }.to raise_error(ActiveRecord::RecordNotUnique, /household_id/)
    expect { create(:household_invitation, invitation_code: invitation.invitation_code) }.to raise_error(ActiveRecord::RecordNotUnique, /invitation_code/)
  end

  it "keeps the code out of inspect and logged SQL (AC-2.11)", :aggregate_failures do
    invitation = nil
    log = debug_sql_log do
      invitation = described_class.create_or_keep!(household)
      expect(described_class.find_live(invitation.formatted_code)).to eq(invitation)
    end

    expect(log).to include("household_invitations", "[FILTERED]")
    [ invitation.invitation_code, invitation.formatted_code ].each do |code|
      expect(log).not_to include(code)
      expect(invitation.inspect).not_to include(code)
      expect(described_class.find(invitation.id).inspect).not_to include(code)
    end
  end

  describe ".create_or_keep_by!" do
    it "makes the code of the household the user manages, read at the time of the write", :aggregate_failures do
      user = create(:user)

      expect(described_class.create_or_keep_by!(user)).to eq(user.membership.household.invitation)
    end

    it "makes none for someone who is no longer a manager, whatever their loaded membership says", :aggregate_failures do
      host = create(:user)
      user = create(:user)
      user.membership # loaded, as a request's before-action leaves it
      join_household(User.find(user.id), of: host)

      expect(described_class.create_or_keep_by!(user)).to be_nil
      expect(described_class.count).to eq(0)
    end
  end

  # No `before`: the `:committed` example builds its rows in its own body.
  describe ".withdraw_by!" do
    it "withdraws the manager's household's code, and answers true with none to withdraw", :aggregate_failures do
      user = create(:user)
      create(:household_invitation, household: user.membership.household)
      other = create(:household_invitation)

      expect(described_class.withdraw_by!(user)).to be(true)
      expect(described_class.all).to contain_exactly(other)
      expect(described_class.withdraw_by!(user)).to be(true)
      expect(described_class.all).to contain_exactly(other)
    end

    it "keeps the code for a plain member and answers false", :aggregate_failures do
      host = create(:user)
      member = join_household(create(:user), of: host)
      code = invitation_code_for(host)

      expect(described_class.withdraw_by!(member)).to be(false)
      expect(described_class.pluck(:invitation_code)).to eq([ code ])
    end

    # A request has the query cache on, and has read the role before the write does (spec 130 AC-2.11).
    it "keeps the code of a manager who stepped down since they were read", :aggregate_failures, :backup, :committed do
      ada = create(:user, name: "Ada")
      sam = join_household(create(:user, name: "Sam"), of: ada)
      Membership.find_by!(user_id: sam.id).update!(role: "manager")
      code = invitation_code_for(ada)

      ActiveRecord::Base.cache do
        expect(Membership.find_by(user_id: ada.id)).to be_manager
        sqlite(instance_database) { it.execute("UPDATE memberships SET role = 'member' WHERE user_id = ?", [ ada.id ]) }

        expect(described_class.withdraw_by!(ada)).to be(false)
      end
      expect(described_class.pluck(:invitation_code)).to eq([ code ])
    end
  end
end

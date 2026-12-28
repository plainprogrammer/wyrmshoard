require "rails_helper"

RSpec.describe Registration, type: :model do
  let(:params) { { name: "Ann", email_address: "ann@example.test", password: "correct horse battery", password_confirmation: "correct horse battery" } }

  it "makes the first user an admin and closes sign-up", :aggregate_failures do
    user = described_class.new(params).save
    expect(user).to be_admin
    expect(InstanceSetting.current).not_to be_sign_up_open
  end

  it "creates non-admin users while sign-up is open" do
    create(:admin)
    InstanceSetting.current.update!(sign_up_open: true)
    expect(described_class.new(params).save).not_to be_admin
  end

  it "refuses when another user exists and sign-up is closed", :aggregate_failures do
    create(:admin)
    registration = described_class.new(params)
    expect(registration.save).to be(false)
    expect(registration).to be_closed
  end

  it "ignores admin and account values in the submission" do
    create(:admin)
    InstanceSetting.current.update!(sign_up_open: true)
    user = described_class.new(params.merge(admin: true, account_id: 999)).save
    expect([ user.admin?, user.account_id ]).not_to include(true, 999)
  end

  it "reports mismatched confirmations on the confirmation field" do
    registration = described_class.new(params.merge(password_confirmation: "something else!"))
    registration.save
    expect(registration.user.errors[:password_confirmation]).to include("doesn't match Password")
  end

  describe ".open?" do
    before do
      create(:admin)
      InstanceSetting.current.update!(sign_up_open: true)
    end

    it "is closed on a hosted instance that can't send mail", :hosted do
      expect(described_class).not_to be_open
    end

    it "is open on a hosted instance that can", :hosted, :password_reset do
      expect(described_class).to be_open
    end

    it "asks nothing of mail with hosted mode off" do
      expect(described_class).to be_open
    end
  end

  # Spec 175: public sign-up where the address is still to be confirmed.
  describe "where the address must be confirmed", :hosted, :password_reset do
    def rows = [ User.count, Account.count, Household.count ]

    before do
      create(:admin)
      InstanceSetting.current.update!(sign_up_open: true)
    end

    it "makes no confirmed user once someone has signed up", :aggregate_failures do
      registration = described_class.new(params)

      expect { expect(registration.save).to be(false) }.not_to change { rows }
      expect(registration).to be_closed
    end

    it "is acceptable for a used address, naming no error, and writes nothing", :aggregate_failures do
      create(:user, email_address: "ann@example.test")
      registration = described_class.new(params)

      expect { expect(registration).to be_acceptable }.not_to change { rows }
      expect(registration.user.errors).to be_empty
    end

    it "is not acceptable with a field error", :aggregate_failures do
      registration = described_class.new(params.merge(name: ""))

      expect(registration).not_to be_acceptable
      expect(registration.user.errors.attribute_names).to eq([ :name ])
    end

    it "answers for a new, a waiting and a confirmed address", :aggregate_failures do
      kind, id = described_class.new(params).save_unconfirmed
      user = User.find(id)
      expect([ kind, user.unconfirmed?, user.admin? ]).to eq([ "confirmation", true, false ])

      confirmed = create(:user, email_address: "bo@example.test")
      expect(described_class.new(params.merge(email_address: "BO@example.test")).save_unconfirmed)
        .to eq([ "registered", confirmed.id ])
    end

    it "makes one account of two submissions for one new address", :aggregate_failures do
      first = described_class.new(params)
      second = described_class.new(params.merge(name: "Mal"))
      [ first, second ].each(&:acceptable?) # each asked before either writes, as two requests would

      made = first.save_unconfirmed

      expect { expect(second.save_unconfirmed).to eq(made) }.not_to change { rows }
      expect(User.find(made.last).name).to eq("Ann")
    end

    it "is closed when sign-up is closed, whether or not the address is used", :aggregate_failures do
      InstanceSetting.current.update!(sign_up_open: false)

      create(:user, email_address: "used@example.test")

      [ params, params.merge(email_address: "used@example.test") ].each do |submitted|
        registration = described_class.new(submitted)

        expect { expect(registration.save_unconfirmed).to eq(:closed) }.not_to change { rows }
        expect(registration).to be_closed
      end
    end
  end

  it "reports a missing or blank confirmation as a mismatch, creating nothing (spec 004 AC-4.1, #230)", :aggregate_failures do
    [ params.except(:password_confirmation), params.merge(password_confirmation: ""), params.merge(password_confirmation: nil) ].each do |attributes|
      registration = described_class.new(attributes)
      expect { expect(registration.save).to be(false) }.not_to change(User, :count)
      expect(registration.user.errors[:password_confirmation]).to eq([ "doesn't match Password" ])
    end
  end
end

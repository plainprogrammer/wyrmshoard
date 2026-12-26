require "rails_helper"

# Spec 122 decisions 1 to 4 and 8: the one write that departs a person from a household, by their own act or a manager's.
RSpec.describe Household::Leaving, type: :model do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  # Every row of every table of the primary database, so that "nothing is written" reads them all.
  def rows
    connection = ActiveRecord::Base.connection
    connection.tables.grep_v(/\Acatalog_names_fts/).sort.to_h do |table|
      [ table, connection.select_all("SELECT * FROM #{connection.quote_table_name(table)} ORDER BY 1").to_a ]
    end
  end

  def leaving(user) = described_class.new(user:)

  # A collection with a row of each kind a collector has: lots, places, a deck with a proxy, a wish, a scanner sitting,
  # a session and a currency of their own.
  def fill_collection(account)
    account.update!(currency: "EUR")
    entry = create(:mtg_printing).entry
    create(:lot, account:, entry:, location: create(:location, account:))
    deck = create(:deck, account:)
    create(:deck_proxy, account:, zone: deck.zone("main"), entry:)
    create(:wish, account:, entry:)
    Scanner::Sitting.add!(account:, printing: entry, finish: "nonfoil", reading_key: SecureRandom.hex(16))
    account.user.sessions.create!
  end

  def export_of(account, at:) = CollectionExport.new(account: Account.find(account.id), at:).to_h

  # The rows of +table+ that differ, as each one's id and the columns that changed.
  def changes(before, after, table)
    now = after[table].index_by { it["id"] }
    before[table].filter_map do |was|
      columns = was.keys.reject { was[it] == now.fetch(was["id"])[it] }
      [ was["id"], columns.sort ] if columns.any?
    end
  end

  # The household +user+ is in, read from the database.
  def household_of(user) = Membership.find_by!(user_id: user.id).household

  def make_manager(user) = Membership.find_by!(user_id: user.id).update!(role: "manager")

  describe "#leave!" do
    it "moves a leaver into a household of one (AC-1.3)", :aggregate_failures do
      join_household(sam, of: ada)
      code = invitation_code_for(ada)
      old = household_of(ada)
      attempt = leaving(sam)

      expect(attempt.leave!).to eq(:left)

      expect(attempt.household_name).to eq("Ada's household")
      expect(sam.membership).to have_attributes(role: "manager")
      expect(sam.membership.household).to have_attributes(name: "Sam's household")
      expect(sam.membership.household).not_to eq(old)
      expect(Account.find(sam.account_id).household).to eq(sam.membership.household)
      expect([ old.reload.name, old.users.to_a, old.invitation.invitation_code ]).to eq([ "Ada's household", [ ada ], code ])
      expect_household_invariants!
    end

    it "changes only the account's household and update time (AC-1.4)", :aggregate_failures do
      join_household(sam, of: ada)
      account = sam.account
      fill_collection(account)
      at = Time.current
      exported, before = export_of(account, at:), rows
      travel 1.hour

      expect(leaving(sam).leave!).to eq(:left)

      after = rows
      expect(after.keys.reject { before[it] == after[it] }).to contain_exactly("accounts", "households", "memberships")
      expect(changes(before, after, "accounts")).to eq([ [ account.id, %w[household_id updated_at] ] ])
      expect(export_of(account, at:)).to eq(exported)
    end

    it "lets a leaver join again (AC-1.5)", :aggregate_failures do
      join_household(sam, of: ada)
      expect(leaving(sam).leave!).to eq(:left)

      expect(Household::Joining.new(user: sam, code: invitation_code_for(ada)).join!).to eq(:joined)
      expect(household_of(sam)).to eq(household_of(ada))
      expect_household_invariants!
    end

    it "refuses the only manager (AC-1.7)", :aggregate_failures do
      join_household(sam, of: ada)
      before = rows
      attempt = leaving(ada)

      expect([ attempt.check, attempt.leave! ]).to eq(%i[only_manager only_manager])
      expect(attempt.household_name).to eq("Ada's household")
      expect(rows).to eq(before)
    end

    it "has nothing for a person alone to leave (AC-1.9)", :aggregate_failures do
      ada
      before = rows
      attempt = leaving(ada)

      expect([ attempt.check, attempt.leave! ]).to eq(%i[alone alone])
      expect(attempt.household_name).to be_nil
      expect(rows).to eq(before)
    end

    it "refuses the second of two managers who leave (AC-1.8)", :aggregate_failures do
      join_household(sam, of: ada)
      make_manager(sam)
      first, second = leaving(ada), leaving(sam)
      expect([ first.check, second.check ]).to eq(%i[ready ready])

      expect([ first.leave!, second.leave! ]).to eq(%i[left alone])
      expect_household_invariants!
    end

    it "refuses the second of two managers who leave a member behind (AC-1.8)", :aggregate_failures do
      join_household(sam, of: ada)
      make_manager(sam)
      join_household(create(:user), of: ada)
      first, second = leaving(ada), leaving(sam)
      expect([ first.check, second.check ]).to eq(%i[ready ready])

      expect([ first.leave!, second.leave! ]).to eq(%i[left only_manager])
      expect_household_invariants!
    end

    # A request has the query cache on: a demotion by another process after the first read must still be seen.
    it "reads past the query cache", :aggregate_failures, :backup, :committed do
      join_household(sam, of: ada)
      make_manager(sam)
      attempt = leaving(ada)

      ActiveRecord::Base.cache do
        expect(attempt.check).to eq(:ready)
        sqlite(instance_database) { it.execute("UPDATE memberships SET role = 'member' WHERE user_id = ?", [ sam.id ]) }

        expect(attempt.leave!).to eq(:only_manager)
      end
    end

    it "leaves everything as it was when a step fails (AC-1.10)", :aggregate_failures do
      join_household(sam, of: ada)
      old = household_of(sam)
      sam.account.update_column(:currency, "XXX") # after the membership is replaced: the account can't be saved
      before = rows

      expect { leaving(sam).leave! }.to raise_error(ActiveRecord::RecordInvalid)
      expect(rows).to eq(before)
      expect(sam.membership.household).to eq(old)
    end
  end

  # Spec 142 decision 9, AC-6.2: what a departure does about the copies the person has borrowed.
  describe "the departed person's loans" do
    let(:shared) { household_collection_of(ada) }

    def lend(to) = lend_to_zone(to, create(:deck, account: to.account), "main", quantity: 2)
    def links = shared.loans.order(:id).map { [ it.borrower_id, it.zone_id.present? ] }

    before do
      join_household(sam, of: ada)
      lend(sam)
      lend(ada)
    end

    it "are cut from them and their deck when they leave, the copies and every name kept", :aggregate_failures do
      names = -> { shared.locations.loans.order(:id).pluck(:name) }
      before = [ names.call, shared.lots.order(:id).pluck(:location_id, :quantity) ]

      expect(leaving(sam).leave!).to eq(:left)

      expect(links).to eq([ [ nil, false ], [ ada.id, true ] ])
      expect([ names.call, shared.lots.order(:id).pluck(:location_id, :quantity) ]).to eq(before)
    end

    it "are cut when a manager removes them" do
      leaving(ada).remove!(sam.id)

      expect(links).to eq([ [ nil, false ], [ ada.id, true ] ])
    end

    it "stay linked when the departure fails", :aggregate_failures do
      sam.update_column(:collection_view, "none") # after the loans are cut and the account moved: the notice can't be saved
      before = links

      expect { leaving(ada).remove!(sam.id) }.to raise_error(ActiveRecord::RecordInvalid)

      expect(links).to eq(before)
    end
  end

  describe "#remove!" do
    # A removal of a member with a collection, an hour after the rows and their export were read: the leaving, what it
    # answered, and the rows and export from before.
    def remove_a_member_with_a_collection
      join_household(sam, of: ada)
      fill_collection(sam.account)
      at = Time.current
      exported, before = export_of(sam.account, at:), rows
      travel 1.hour
      attempt = leaving(ada)
      [ attempt, attempt.remove!(sam.id.to_s), before, exported, at ]
    end

    it "removes a plain member and keeps the notice (AC-2.3, AC-4.3)", :aggregate_failures do
      attempt, removed, = remove_a_member_with_a_collection

      expect(removed).to eq(sam)
      expect([ attempt.household_name, removed.removed_from_household ]).to eq([ "Ada's household", "Ada's household" ])
      expect(removed.membership).to be_manager
      expect(removed.membership.household).to have_attributes(name: "Sam's household")
      expect_household_invariants!
    end

    it "changes only the account's household, the notice and their update times (AC-2.4, AC-4.5)", :aggregate_failures do
      _, _, before, exported, at = remove_a_member_with_a_collection
      after = rows

      expect(after.keys.reject { before[it] == after[it] }).to contain_exactly("accounts", "households", "memberships", "users")
      expect(changes(before, after, "accounts")).to eq([ [ sam.account_id, %w[household_id updated_at] ] ])
      expect(changes(before, after, "users")).to eq([ [ sam.id, %w[removed_from_household updated_at] ] ])
      expect(export_of(sam.account, at:)).to eq(exported)
      expect(exported.to_json).not_to match(/household/i)
    end

    it "takes the member's id as an integer", :aggregate_failures do
      join_household(sam, of: ada)

      expect(leaving(ada).remove!(sam.id)).to eq(sam)
      expect(household_of(sam)).not_to eq(household_of(ada))
    end

    # Ada's household with Sam and an admin as plain members, Bea as a second manager and someone who has left, beside
    # another household: every removal that must be refused, as actor and id.
    def refused_removals
      bea, gone, stranger = %w[Bea Gone Stranger].map { create(:user, name: it) }
      admin = create(:user, name: "Admin", admin: true)
      [ sam, bea, admin, gone ].each { join_household(it, of: ada) }
      make_manager(bea)
      join_household(create(:user), of: stranger)
      leaving(gone).leave!
      [ [ sam, admin.id ], [ admin, sam.id ], # plain members, the admin flag giving nothing
        [ ada, ada.id ], [ ada, bea.id ], # themself, another manager
        [ ada, stranger.id ], [ ada, User.maximum(:id) + 1 ], [ ada, "#{sam.id}abc" ], [ ada, "" ], [ ada, nil ], [ ada, gone.id ] ]
    end

    it "refuses a removal it must not make (AC-2.5, AC-2.6)", :aggregate_failures do
      attempts = refused_removals
      before = rows

      attempts.each do |actor, id|
        expect { leaving(actor).removable(id) }.to raise_error(ActiveRecord::RecordNotFound), "removable(#{id.inspect}) by #{actor.name}"
        expect { leaving(actor).remove!(id) }.to raise_error(ActiveRecord::RecordNotFound), "remove!(#{id.inspect}) by #{actor.name}"
      end
      expect(rows).to eq(before)
    end

    it "refuses an actor demoted since the page was drawn (AC-2.8)", :aggregate_failures do
      join_household(sam, of: ada)
      make_manager(join_household(create(:user), of: ada))
      attempt = leaving(ada)
      expect([ attempt.removable(sam.id).user, attempt.household_name ]).to eq([ sam, "Ada's household" ])
      Membership.find_by!(user_id: ada.id).update!(role: "member")
      before = rows

      expect { attempt.remove!(sam.id) }.to raise_error(ActiveRecord::RecordNotFound)
      expect(rows).to eq(before)
    end

    it "reads past the query cache for a removal too (AC-2.8)", :aggregate_failures, :backup, :committed do
      join_household(sam, of: ada)
      attempt = leaving(ada)

      ActiveRecord::Base.cache do
        expect(attempt.removable(sam.id).user).to eq(sam)
        sqlite(instance_database) { it.execute("UPDATE memberships SET role = 'member' WHERE user_id = ?", [ ada.id ]) }

        expect { attempt.remove!(sam.id) }.to raise_error(ActiveRecord::RecordNotFound)
      end
      expect(household_of(sam)).to eq(household_of(ada))
    end

    it "leaves everything as it was when a step fails (AC-1.10)", :aggregate_failures do
      join_household(sam, of: ada)
      old = household_of(sam)
      sam.update_column(:collection_view, "none") # after the account is moved: the notice can't be saved
      before = rows

      expect { leaving(ada).remove!(sam.id) }.to raise_error(ActiveRecord::RecordInvalid)
      expect(rows).to eq(before)
      expect(User.find(sam.id).membership.household).to eq(old)
    end
  end
end

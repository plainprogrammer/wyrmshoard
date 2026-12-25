require "rails_helper"

# Spec 130 FR-1: the writes by which a manager makes a member a manager, or stops being one.
RSpec.describe Household::Roles, type: :model do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  # No `before`: a later `:committed` example in this file must build its rows in its own body.
  def join_sam = join_household(sam, of: ada) # once per example
  def roles(user) = described_class.new(user:)
  def role_of(user) = Membership.find_by!(user_id: user.id).role
  def make_manager(user) = Membership.find_by!(user_id: user.id).update!(role: "manager")

  # Every row a role change could reach, by table and id.
  def rows
    [ User, Account, Membership, Household, Household::Invitation ].to_h { |model| [ model.name, model.order(:id).map(&:attributes) ] }
  end

  # The rows that differ, as each one's model, id and changed columns; a row made or removed fails the comparison of ids.
  def changes(before, after)
    expect(after.transform_values { |list| list.pluck("id") }).to eq(before.transform_values { |list| list.pluck("id") })
    before.flat_map do |model, list|
      list.zip(after.fetch(model)).filter_map do |was, now|
        columns = was.keys.reject { was[it] == now[it] }
        [ model, was["id"], columns.sort ] if columns.any?
      end
    end
  end

  def role_change_of(user) = [ "Membership", Membership.find_by!(user_id: user.id).id, %w[role updated_at] ]

  it "makes a plain member a manager" do
    join_sam
    roles(ada).promote!(sam.id.to_s)
    expect(role_of(sam)).to eq("manager")
  end

  it "refuses the only manager's stepping down", :aggregate_failures do
    join_sam
    expect(roles(ada).step_down!).to eq(:only_manager)
    expect(role_of(ada)).to eq("manager")
  end

  it "answers nil for another manager and 404 for the rest", :aggregate_failures do
    join_sam
    noor = join_household(create(:user, name: "Noor"), of: ada)
    make_manager(noor)
    stranger = create(:user, name: "Stranger")
    before = rows

    expect(roles(ada).promotable(noor.id.to_s)).to be_nil
    [ [ ada, ada.id ], [ ada, stranger.id ], [ ada, 999_999 ], [ ada, "12abc" ], [ sam, noor.id ] ].each do |actor, id|
      expect { roles(actor).promotable(id.to_s) }.to raise_error(ActiveRecord::RecordNotFound), "promotable(#{id}) by #{actor.name}"
      expect { roles(actor).promote!(id.to_s) }.to raise_error(ActiveRecord::RecordNotFound), "promote!(#{id}) by #{actor.name}"
    end
    expect(rows).to eq(before)
  end

  it "writes the role and nothing else", :aggregate_failures do
    join_sam
    invitation_code_for(ada)
    before = rows
    travel 1.hour

    expect(roles(ada).promote!(sam.id.to_s)).to eq(sam)

    expect(changes(before, rows)).to eq([ role_change_of(sam) ])
    expect(role_of(sam)).to eq("manager")
  end

  it "writes nothing for a second promotion", :aggregate_failures do
    join_sam
    roles(ada).promote!(sam.id.to_s)
    before = rows
    travel 1.hour

    expect(roles(ada).promote!(sam.id.to_s)).to be_nil
    expect(rows).to eq(before)
  end

  it "refuses a promotion by an actor demoted since the request read them", :aggregate_failures, :backup, :committed do
    join_sam
    make_manager(join_household(create(:user, name: "Noor"), of: ada))
    attempt = roles(ada)

    ActiveRecord::Base.cache do
      expect(attempt.promotable(sam.id.to_s).user).to eq(sam)
      sqlite(instance_database) { it.execute("UPDATE memberships SET role = 'member' WHERE user_id = ?", [ ada.id ]) }

      expect { attempt.promote!(sam.id.to_s) }.to raise_error(ActiveRecord::RecordNotFound)
    end
    expect(role_of(sam)).to eq("member")
  end

  it "answers what stepping down would do", :aggregate_failures do
    join_sam
    alone = create(:user, name: "Alone")
    before = rows

    expect({ only_manager: roles(ada).check_step_down, plain_member: roles(sam).check_step_down, alone: roles(alone).check_step_down })
      .to eq(only_manager: :only_manager, plain_member: :nothing, alone: :nothing)
    expect(rows).to eq(before)

    make_manager(sam)
    before = rows

    expect(roles(ada).check_step_down).to eq(:ready)
    expect(rows).to eq(before)
  end

  it "steps down, writing the role and nothing else", :aggregate_failures do
    join_sam
    make_manager(sam)
    invitation_code_for(ada)
    before = rows
    travel 1.hour

    expect(roles(ada).step_down!).to eq(:stepped_down)

    expect(changes(before, rows)).to eq([ role_change_of(ada) ])
    expect(role_of(ada)).to eq("member")
    after = rows
    expect(roles(ada).step_down!).to eq(:nothing)
    expect(rows).to eq(after)
  end

  it "lets one of two managers step down at once", :aggregate_failures do
    join_sam
    make_manager(sam)
    first, second = roles(ada), roles(sam)
    expect([ first.check_step_down, second.check_step_down ]).to eq(%i[ready ready])

    expect([ first.step_down!, second.step_down! ]).to eq(%i[stepped_down only_manager])
    expect_household_invariants!
  end

  it "refuses stepping down after the other left", :aggregate_failures do
    join_sam
    make_manager(sam)
    join_household(create(:user), of: ada)
    bo = create(:user, name: "Bo")
    cy = join_household(create(:user, name: "Cy"), of: bo)
    make_manager(cy)
    with_a_member, with_no_one_else = roles(sam), roles(cy)
    expect([ with_a_member.check_step_down, with_no_one_else.check_step_down ]).to eq(%i[ready ready])

    expect([ ada, bo ].map { Household::Leaving.new(user: it).leave! }).to eq(%i[left left])

    expect([ with_a_member.step_down!, with_no_one_else.step_down! ]).to eq(%i[only_manager nothing])
    expect([ role_of(sam), role_of(cy) ]).to eq(%w[manager manager])
    expect_household_invariants!
  end

  # The three writes that take a manager away, each answering whether it was made (AC-4.1). Writes are serialized, so two
  # at once are one after the other, in either order.
  {
    "steps down" => ->(user) { described_class.new(user:).step_down! == :stepped_down },
    "leaves" => ->(user) { Household::Leaving.new(user:).leave! == :left },
    "is deleted" => ->(user) { User.find(user.id).destroy != false }
  }.to_a.repeated_permutation(2) do |(first, write_first), (second, write_second)|
    it "Ada #{first}, then Bo #{second}: the second is refused", :aggregate_failures do
      bo = create(:user, name: "Bo")
      join_household(bo, of: ada)
      make_manager(bo)
      join_sam

      expect([ instance_exec(ada, &write_first), instance_exec(bo, &write_second) ]).to eq([ true, false ])
      expect_household_invariants!
    end
  end

  # A request has the query cache on: a demotion by another process after the first read must still be seen.
  it "decides stepping down on the roles as committed", :aggregate_failures, :backup, :committed do
    join_sam
    make_manager(sam)
    attempt = roles(ada)

    ActiveRecord::Base.cache do
      expect(attempt.check_step_down).to eq(:ready)
      sqlite(instance_database) { it.execute("UPDATE memberships SET role = 'member' WHERE user_id = ?", [ sam.id ]) }

      expect(attempt.step_down!).to eq(:only_manager)
    end
    expect(role_of(ada)).to eq("manager")
  end
end

require "rails_helper"

RSpec.describe Household::Roles, type: :model do
  let(:ada) { create(:user, name: "Ada") }
  let(:sam) { create(:user, name: "Sam") }

  # No `before`: a later `:committed` example in this file must build its rows in its own body.
  def join_sam = join_household(sam, of: ada) # once per example
  def roles(user) = described_class.new(user:)
  def role_of(user) = Membership.find_by!(user_id: user.id).role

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
end

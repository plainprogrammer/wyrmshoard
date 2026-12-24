# Households of several people for specs (spec 120): made as a person makes one, with a code and `Household::Joining`.
module HouseholdHelpers
  # The live code of the household +user+ is in, made when it has none.
  #
  # @param user [User]
  # @return [String] the code as stored
  def invitation_code_for(user) = Household::Invitation.create_or_keep!(Membership.find_by!(user:).household).invitation_code

  # Moves +user+, who must be alone, into the household +of+ is in, as a plain member, and fails the example if that is refused.
  #
  # @param user [User] the joiner
  # @param of [User] someone in the household to join
  # @return [User] the joiner
  def join_household(user, of:)
    expect(Household::Joining.new(user:, code: invitation_code_for(of)).join!).to eq(:joined)
    user
  end
end

RSpec.configure { |config| config.include HouseholdHelpers }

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

  # A household of two made as people make one: the second joins with the first's code. The household collection is made
  # here too, because a join makes none yet (spec 123, the join's own task); an example about its making joins by itself.
  #
  # @param name [String] the joined member's name
  # @return [Array(User, User)] the owner, then the member
  def household_of_two(name: "Sam")
    owner = create(:user)
    member = join_household(create(:user, name:), of: owner)
    owner.membership.reload.household.ensure_shared_account!
    [ owner, member ]
  end

  # The household's shared account, read through the membership.
  #
  # @param user [User] a member
  # @return [Account]
  # @raise [ActiveRecord::RecordNotFound] when the household has none
  def household_collection_of(user) = Account.shared.find_by!(household_id: Membership.find_by!(user:).household_id)

  # Puts every session of +user+ in the household collection, as the switch does; call it after sign_in_as.
  #
  # @param user [User]
  # @return [void]
  def use_household_collection(user) = Session.where(user:).update_all(shared_collection: true)

  # Puts every session of +user+ back in their own collection.
  #
  # @param user [User]
  # @return [void]
  def use_own_collection(user) = Session.where(user:).update_all(shared_collection: false)

  # The field a form drawn for the household collection sends (spec 123 decision 7).
  #
  # @return [Hash]
  def drawn_for_household = { kind: "shared" }

  # The field a form drawn for the own collection sends (spec 123 decision 7).
  #
  # @return [Hash]
  def drawn_for_own = { kind: "personal" }
end

RSpec.configure { |config| config.include HouseholdHelpers }

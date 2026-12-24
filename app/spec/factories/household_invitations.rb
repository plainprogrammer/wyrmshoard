FactoryBot.define do
  # The factory's own household has no member: an example that checks the household invariants passes a user's household.
  factory :household_invitation, class: "Household::Invitation" do
    household
    invitation_code { SecureRandom.alphanumeric(Household::Invitation::CODE_LENGTH, chars: Household::Invitation::ALPHABET.chars) }
    expires_at { Household::Invitation::LIFETIME.from_now }
  end
end

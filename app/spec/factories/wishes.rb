FactoryBot.define do
  factory :wish do
    account { association(:user).account }
    entry { nil }
    identity { entry&.identity || association(:catalog_identity) }
    quantity { 1 }
  end
end

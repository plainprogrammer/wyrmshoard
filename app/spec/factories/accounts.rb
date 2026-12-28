FactoryBot.define do
  factory :household do
    sequence(:name) { |n| "Household #{n}" }
  end

  factory :account do
    household
  end

  factory :user do
    sequence(:name) { |n| "Collector #{n}" }
    sequence(:email_address) { |n| "collector#{n}@example.test" }
    password { "correct horse battery" }

    # Made by public sign-up and still waiting to confirm the address (spec 175).
    trait :unconfirmed do
      unconfirmed_since { Time.current }
    end

    factory :admin do
      admin { true }
    end
  end
end

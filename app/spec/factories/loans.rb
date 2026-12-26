FactoryBot.define do
  # A deck name of its own for each loan's deck, since one member may hold several loans.
  sequence(:loan_deck_name) { |n| "Loan deck #{n}" }

  # A loan as a borrow leaves it (spec 142): in the household collection of +member+, with its loan location named for them,
  # linked to the Main zone of a new deck of theirs. It holds no lot; make one in `loan.location` of `loan.account`.
  factory :loan do
    transient do
      member { association(:user) }
    end

    account { member.membership.household.ensure_shared_account! }
    borrower { member }
    zone { association(:deck, account: member.account, name: generate(:loan_deck_name)).zone("main") }
    location { account.locations.create!(kind: "loan", loan_name: member.name) }

    trait :unlinked do
      borrower { nil }
      zone { nil }
    end
  end
end

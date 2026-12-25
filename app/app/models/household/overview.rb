class Household
  # One household on the admin users page: the household, its members and the copies in its household collection, and
  # nothing else of that collection (spec 131 decisions 1 to 3, hosted-door rule 2).
  #
  # @see file:tenancy-and-accounts.md
  Overview = Data.define(:household, :members, :copies) do
    # The households that have a household collection, by name without regard to case (letters outside ASCII included,
    # which SQLite's `NOCASE` leaves apart), then by id; each one's members in the household page's order. Built from the
    # users and counts the page has already read, so it costs one query, however many households there are.
    #
    # @param users [Array<User>] every user of the instance, with `membership: :household` loaded
    # @param copies [Hash{Integer => Integer}] copies by account id, household collections included
    # @return [Array<Household::Overview>]
    def self.list(users, copies:)
      # Admin-only cross-account read (spec 131): which households have a household collection, and that account's id.
      collections = Account.shared.pluck(:household_id, :id).to_h
      listed = users.group_by { it.membership.household }.filter_map do |household, members|
        account_id = collections[household.id]
        next unless account_id

        new(household:, members: members.sort_by { [ it.membership.created_at, it.membership.id ] }, copies: copies.fetch(account_id, 0))
      end
      listed.sort_by { [ it.household.name.downcase, it.household.id ] }
    end
  end
end

class Household
  # A household's invitation code: the short secret a manager passes on, with which another person joins (spec 120
  # decisions 1 to 5). A household has at most one. It is stored as it is, not as a digest, because the manager's page shows
  # it again; `invitation_code` is a filtered parameter, so it stays out of logs and `inspect`. An expired row is inert:
  # nothing sweeps it, it is replaced by the next code or goes with its household.
  class Invitation < ApplicationRecord
    # How long a code lasts (spec 120 decision 2; the maintainer's ruling of 2026-12-24).
    LIFETIME = 7.days
    # 32^8 codes, about 1.1 × 10^12: the arithmetic of the attempt limit is built on it (spec 120 decisions 1 and 10).
    CODE_LENGTH = 8
    # Crockford's base 32: no I, L, O or U, so a code read off a screen or typed by hand is not misread.
    ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ".freeze

    belongs_to :household

    # The codes that still work: those whose expiry is later than now, so the instant of expiry is already expired.
    #
    # @return [ActiveRecord::Relation]
    def self.live = where(arel_table[:expires_at].gt(Time.current))

    # Reads what a person typed or pasted as the code it stands for: spaces, hyphens, dashes and line breaks are dropped,
    # case doesn't matter, and the letters the alphabet leaves out read as the digits they look like (spec 120 decision 1).
    #
    # @param text [String, nil] what was entered
    # @return [String, nil] the code as stored, or nil when the text can't be one, so it is never looked up
    def self.normalize(text)
      code = text.to_s.gsub(/[^[:alnum:]]/, "").upcase.tr("OIL", "011")
      code if code.length == CODE_LENGTH && code.each_char.all? { ALPHABET.include?(it) }
    end

    # The live code that what was entered names, in any household. The one deliberate read across households: a joiner is
    # not yet in the household whose code they hold, so there is nothing of theirs to scope it through (spec 120, Interface
    # Contracts).
    #
    # @param text [String, nil] what was entered
    # @return [Household::Invitation, nil] nil for text that isn't a code (no query runs) and for a code that doesn't work
    def self.find_live(text)
      code = normalize(text)
      code && live.find_by(invitation_code: code)
    end

    # The household's live code, made when it has none. A live one is kept, so a double submit or a second tab never changes
    # a code already passed on; an expired one is replaced (spec 120 decision 4). One transaction (IMMEDIATE on SQLite), so
    # two requests can't both insert.
    #
    # @param household [Household] the household the code is for
    # @return [Household::Invitation] `previously_new_record?` is true only when this call made it
    def self.create_or_keep!(household)
      transaction do
        invitation = find_by(household_id: household.id)
        next invitation if invitation&.live?

        invitation&.destroy!
        create!(household:, invitation_code: SecureRandom.alphanumeric(CODE_LENGTH, chars: ALPHABET.chars), expires_at: LIFETIME.from_now)
      end
    end

    # The same for the household +user+ manages, with the membership read in the transaction that makes the code: a person
    # who has stepped down (spec 130 decision 9), or whose own join committed, since the request began is no longer that
    # household's manager, and after a join it may be gone.
    #
    # @param user [User]
    # @return [Household::Invitation, nil] nil, with nothing written, when the user manages no household
    def self.create_or_keep_by!(user)
      ActiveRecord::Base.uncached do
        transaction do
          membership = Membership.find_by(user_id: user.id)
          create_or_keep!(membership.household) if membership&.manager?
        end
      end
    end

    # Withdraws the code of the household +user+ manages, live or expired, with the membership read in the transaction
    # that removes it and past the query cache: a person who has stepped down, or joined elsewhere, since the request read
    # their role withdraws nothing (spec 130 decision 9). Safe to call twice.
    #
    # @param user [User]
    # @return [Boolean] false, with nothing written, when the user manages no household; else true, whether or not there was
    #   a code to withdraw
    def self.withdraw_by!(user)
      ActiveRecord::Base.uncached do
        transaction do
          membership = Membership.find_by(user_id: user.id)
          next false unless membership&.manager?

          membership.household.invitation&.destroy!
          true
        end
      end
    end

    # Whether the code still works.
    #
    # @return [Boolean]
    def live? = expires_at > Time.current

    # The code as a person reads it, in two groups of four (spec 120 decision 1).
    #
    # @return [String]
    def formatted_code = "#{invitation_code.first(CODE_LENGTH / 2)}-#{invitation_code.last(CODE_LENGTH / 2)}"
  end
end

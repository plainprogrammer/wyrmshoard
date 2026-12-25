# The one way across a member's own collection and their household's shared one (spec 139 FR-1, ADR 0038): every write
# that touches both goes through {.write}, which reads the membership and both accounts inside the write and refuses
# anyone else. Its callers take no account, household or user id from a request: they pass the signed-in user, the kind of
# collection the copies go to and the stamp their page was drawn with.
#
# What a caller's block may rely on, and must do:
# * one transaction is open, or the caller's is joined, and the query cache is off for the whole block;
# * the write lock is held from the first statement, even inside a transaction that had not taken it; one made stale by
#   another's commit fails instead of going on;
# * it is yielded the source and the destination, the only two accounts it writes through or judges by. It reads every row
#   it judges itself, by id, through them, and never takes a record read before the call;
# * it rolls back both collections if it raises. A caller with its own transaction lets the error leave the outermost one:
#   it never rescues inside it and never raises `ActiveRecord::Rollback`, since no savepoint is taken.
#
# @see file:tenancy-and-accounts.md
class Household::Crossing
  # A crossing that may not be made: nothing was written.
  Refused = Class.new(StandardError)

  # The opaque text a crossing page's form carries, as `household_stamp`, for the household collection it was drawn for
  # (spec 139 decision 4): a form drawn in a household since left then matches no other. The same collection always gives
  # the same text, and it shows no id. Reads and writes nothing.
  #
  # @param household_collection [Account] a shared account
  # @return [String] 64 hex digits
  def self.stamp(household_collection)
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.key_generator.generate_key("household/crossing"), household_collection.id.to_s)
  end

  # Runs one write across the user's own collection and the household collection of the household they are now in. The
  # class comment has what the block may rely on.
  #
  # @example
  #   Household::Crossing.write(user: Current.user, to: "shared", stamp: params[:household_stamp]) do |source, destination|
  #     lot = source.lots.find(params[:lot_id])
  #   end
  #
  # @param user [User] the signed-in member
  # @param to [String] the destination's kind, `"personal"` or `"shared"`
  # @param stamp [String, nil] what {.stamp} gave the page; anything else is refused
  # @yieldparam source [Account] the collection the other of +to+ names
  # @yieldparam destination [Account] the collection +to+ names
  # @return [Object] the block's value
  # @raise [Refused] having written nothing, unless the user has an own and a household collection, +to+ is one of the two
  #   kinds and +stamp+ is that household collection's
  # @raise [ActiveRecord::StatementInvalid] when the caller's transaction is stale, having run no block
  def self.write(user:, to:, stamp:)
    ActiveRecord::Base.uncached do
      ActiveRecord::Base.transaction do
        # First, a write that touches no row. A transaction of ours is IMMEDIATE and holds the lock already, but a caller's
        # may have been begun deferred: this takes SQLite's write lock before anything is read to be judged, or fails.
        Account.where(id: nil).update_all("id = id")

        own = Account.personal.joins(:user).find_by(users: { id: user.id })
        shared = user.household_collection
        raise Refused unless own && shared && Account.kinds.value?(to) && stamp.is_a?(String) &&
          ActiveSupport::SecurityUtils.secure_compare(stamp, self.stamp(shared))

        to == "shared" ? yield(own, shared) : yield(shared, own)
      end
    end
  end
end

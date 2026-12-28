# One member's sitting in build mode on one deck of one collection (spec 173 FR-4): where cut copies go and the last
# action, kept across page loads and devices from the first change until "Done". It is working state, left out of the
# export. It goes with its deck by the database; a removed cuts place leaves it with none. Reading the page makes none.
#
# Takes the account and the member explicitly; never reads `Current.account`.
# @see file:collection-and-lots.md
class Deck::BuildSitting < ApplicationRecord
  self.table_name = "deck_build_sittings"
  include MemberWorkingState

  belongs_to :account
  belongs_to :deck_location, class_name: "Location", foreign_key: :location_id
  belongs_to :cuts_location, class_name: "Location", optional: true

  # The member's open sitting on the deck. One query; writes nothing.
  #
  # @param account [Account] the working collection
  # @param user [User] the member
  # @param deck [Deck]
  # @return [Deck::BuildSitting, nil] nil before the first change and after {.finish!}
  def self.of(account:, user:, deck:) = find_by(account:, user:, location_id: deck.location_id)

  # The member's sitting on the deck, made when there is none. Safe to call twice and inside a transaction.
  #
  # @param account [Account]
  # @param user [User]
  # @param deck [Deck] a deck of +account+
  # @return [Deck::BuildSitting]
  def self.start!(account:, user:, deck:)
    transaction { of(account:, user:, deck:) || create!(account:, user:, location_id: deck.location_id) }
  end

  # Sets where the sitting's cut copies go, starting the sitting when there is none.
  #
  # @param account [Account]
  # @param user [User]
  # @param deck [Deck]
  # @param location [Location, nil] a place of +account+, which the caller has looked up there, or nil for no location
  # @return [Deck::BuildSitting]
  def self.choose!(account:, user:, deck:, location:)
    transaction { start!(account:, user:, deck:).tap { it.update!(cuts_location: location) } }
  end

  # Ends the member's sitting on the deck, if any: the next one has no cuts place and nothing to undo.
  #
  # @param account [Account]
  # @param user [User]
  # @param deck [Deck]
  # @return [void] safe to call twice
  def self.finish!(account:, user:, deck:) = of(account:, user:, deck:)&.destroy!

  # The last action as {#record!} took it, its keys as JSON gives them back (Strings once reloaded).
  #
  # @return [Hash, nil] nil before the first action
  def action = last_action

  # Whether the last action has something for Undo to put back: copies or proxies it moved or removed. An undone action
  # has none, so there is one Undo (spec 173 decision 8).
  #
  # @return [Boolean] false before the first action
  def undoable? = action.present? && (action["lots"].present? || action["proxies"].present?)

  # Keeps an action as the last one and counts it, so that an older page's Undo can be told apart. One write; call it
  # inside the transaction of the action it records.
  #
  # @param action [Hash] JSON values only
  # @return [true]
  def record!(action) = update!(last_action: action, action_number: action_number + 1)

  # Which action Undo would take back, as the page's form sends it: this sitting and its count of actions. The count alone
  # starts again with each sitting, so an Undo left on a page from before "Done" would name a later action (spec 173
  # AC-4.7). A sitting's id is never used twice.
  #
  # @return [String]
  def undo_mark = "#{id}-#{action_number}"
end

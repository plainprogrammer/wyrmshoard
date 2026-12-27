# The selection frame for one card (spec 088 decisions 3, 4, 15; reworks spec 009 Story 2's Other printings): its printings with
# one first, 20 at a time, for "All printings" from a possible-cards row and "Show 20 more". The same partial the reading's answer
# renders, so the camera and the scanner stay on the page. Params: card (the identity's external key), key (the reading key),
# set, number, finish_hint, artwork (as the reading's candidates carry them), match (the printing that goes first), band (its
# band state, a closed list), read (the language the collector line read, a code the collectible knows), limit and current (the
# printing to centre). The sitting's language is read from the sitting, never from the request (spec 163, Interface Contracts).
class Scanner::PrintingsController < ApplicationController
  include ScannerSitting

  # A GET, but its add buttons would file into the collection the session works in now, so it is checked as a write is
  # (spec 123 decision 7).
  drawn_for_reads :index

  def index
    key = params.expect(:key)
    return head(:not_found) unless Scanner::Sitting::KEY_FORMAT.match?(key)

    identity = Catalog::Identity.where(collectible_type: MTG::Reading::COLLECTIBLE_TYPE).find_by!(external_key: params.expect(:card))
    artwork = params[:artwork].to_s[MTG::Art::Sent::ID] # an invalid or unknown id is ignored (spec 011 AC-7.5)
    match = identity.entries.includes(:set).find_by(external_key: params[:match].to_s) ||
      Scanner::OtherPrintings.new(identity:, set_code: params[:set], number: params[:number], artwork:).entries.first
    return head(:not_found) unless match

    Catalog::Entry.preload_extensions([ match ])
    read = params[:read].to_s.presence_in(Catalog.collecting_for(MTG::Reading::COLLECTIBLE_TYPE).languages.keys)
    @selection = Scanner::Selection.for_card(identity:, match:, state: params[:band], key:, set: params[:set].to_s.presence, number: params[:number].to_s.presence,
      finish_hint: params[:finish_hint].to_s.presence, artwork:, limit: params[:limit], current: params[:current].to_s.presence,
      language: member_sitting&.language, read:)
  end

  private
    # 200 and the frame itself, with the sentence in place of the row, so that no add button is left (spec 123, "The
    # scanner's refusals"): any other answer would leave the frame as it was.
    def refuse_drawn_for(message) = render(:refused, locals: { message: })
end

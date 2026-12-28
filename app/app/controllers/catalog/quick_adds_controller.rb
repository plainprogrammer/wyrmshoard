# Adds one copy of a printing with nothing else specified (spec 004 Story 7).
class Catalog::QuickAddsController < ApplicationController
  include CardPrices

  FULL_LOT = "You already have the most copies one lot can hold (9,999).".freeze
  HOUSEHOLD_FULL_LOT = "The household collection already holds the most copies one lot can hold (9,999).".freeze

  def create
    @entry = Catalog::Entry.find_by!(external_key: params[:entry_external_key])
    Lot.add!(account: Current.account, entry: @entry)
    redirect_to safe_return_to(catalog_entry_path(@entry, **card_params)), status: :see_other,
      notice: "Added 1 × #{@entry.name} (#{helpers.set_number(@entry)}) to #{helpers.added_to(nil)}."
  rescue ActiveRecord::RecordInvalid
    refuse helpers.full_lot_message
  rescue Household::EntryLimit::Reached => error
    refuse helpers.entry_limit_refusal(error)
  end

  private
    def refuse(message)
      respond_to do |format|
        # Scripting on (AC-7.3a): show the message and leave the page as it is.
        format.turbo_stream do
          render turbo_stream: turbo_stream.update("status", partial: "shared/status_message", locals: { message:, alert: true }),
            status: :unprocessable_content
        end
        format.html { render_card_page(message) }
      end
    end

    def render_card_page(message)
      flash.now[:alert] = message
      Catalog::Entry.preload_extensions([ @entry ])
      @overview = Catalog::CardOverview.new(account: Current.account, entry: @entry, households: Current.households_show?)
      prepare_card_prices
      render "catalog/entries/show", status: :unprocessable_content
    end
end

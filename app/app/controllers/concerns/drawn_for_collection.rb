# The drawn-for rule (spec 123 decision 7, FR-2; spec 113 decision 5): a write lands only in the collection its page was
# drawn for. A form says which that was in `kind` (`personal` or `shared`, never an account), and a signed-in request
# that writes is refused, before it reads a record of the working collection, when the session works in the other one, or
# when it names none while households show.
#
# A crossing (spec 139) is checked here like any write, for the collection it moves from, and also writes the other
# collection of the member's pair: the stamp its page was drawn with pins the household that one belongs to
# ({Household::Crossing}).
#
# `ApplicationController` includes it, so a controller is checked unless it says it acts on no collection
# (`acts_on_no_collection`): a new page is covered by default. A GET is a read and isn't checked unless the controller
# names it (`drawn_for_reads`). A controller that answers a refusal in its own way overrides {#refuse_drawn_for}.
#
# The check compares with `Current.account`, the collection the request then writes, resolved once a request.
#
# @see file:tenancy-and-accounts.md
module DrawnForCollection
  extend ActiveSupport::Concern
  include CollectionLanding

  # What a request with no kind, or one that names no collection, is answered with.
  RELOAD = "Nothing was changed. Reload the page and try again.".freeze

  # The sentence for a request whose page was drawn for the other collection than +account+ (spec 113 decision 5).
  #
  # @param account [Account] the working collection, the one the collector is in now
  # @return [String]
  def self.message(account)
    if account.shared?
      "Nothing was changed. This page was for your collection, and you're now in the household collection."
    else
      "Nothing was changed. This page was for the household collection, and you're now in your collection."
    end
  end

  included do
    # Whether this controller's pages read and write a collection; {#acts_on_collection?} asks it, views too.
    class_attribute :acts_on_collection, instance_writer: false, default: true
    # The GET actions checked as writes are.
    class_attribute :checked_reads, instance_writer: false, default: [].freeze

    before_action :refuse_another_collections_page
  end

  class_methods do
    # Says that this controller's requests read and write no collection: they are not checked, and the forms its pages
    # draw carry no kind. Inherited by subclasses.
    #
    # @return [void]
    def acts_on_no_collection = self.acts_on_collection = false

    # Names GET actions whose answer is of one collection, such as a download, so they are checked as writes are.
    #
    # @param actions [Array<Symbol>]
    # @return [void]
    def drawn_for_reads(*actions) = self.checked_reads += actions.map(&:to_s)
  end

  private
    # A request that isn't signed in writes no collection; authentication answers it. `authenticated?` resumes the session,
    # which a controller that allows visitors may otherwise do in a later callback of its own.
    def refuse_another_collections_page
      return unless acts_on_collection? && (checked_reads.include?(action_name) || !(request.get? || request.head?)) && authenticated?

      kind = params[:kind]
      if kind.nil?
        # A request that names no kind is taken as the own collection's while households don't show.
        refuse_drawn_for(RELOAD) if Current.households_show?
      elsif kind != Current.account.kind
        refuse_drawn_for(Account.kinds.value?(kind) ? DrawnForCollection.message(Current.account) : RELOAD)
      end
    end

    # Answers a refused request: back to the page of the table with the sentence as the alert. Overridden where a page
    # says it in its own place; an override must render or redirect, which is what stops the action.
    #
    # @param message [String]
    # @return [void]
    def refuse_drawn_for(message)
      redirect_to collection_landing(request.referer, account: drawn_for_account || Current.account), status: :see_other, alert: message
    end

    # The collection the request's kind names, found from the user and never from an id; nil when it names none, or the
    # household's and the user's household has none now.
    def drawn_for_account
      case params[:kind]
      when "personal" then Current.user.account
      when "shared" then Current.user.household_collection
      end
    end
end

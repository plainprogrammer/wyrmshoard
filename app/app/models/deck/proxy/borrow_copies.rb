# "Use a household copy" (spec 142 Story 2): Use my copy's page over the household collection's free copies, which are
# borrowed for the proxy's zone instead of moved into it. The write is a crossing (`Household::Crossing`): it reads the
# membership and both accounts inside itself, finds the proxy again through the member's own one, judges the picks against the
# household's free lots, lends them ({Loan::Borrowing}) and lowers the proxy, or changes neither collection. What the page
# posts and what a refusal reads are {Deck::Proxy::UseCopies}'.
# @see file:collection-and-lots.md
class Deck::Proxy::BorrowCopies < Deck::Proxy::UseCopies
  # @param proxy [Deck::Proxy] a proxy of the member's own deck
  # @param user [User] the signed-in member
  # @param stamp [String, nil] the page's `household_stamp`; only {#save} judges it
  # @param typed [Hash] `lots` as posted: lot id => text
  # @param shown [Hash] `shown` as posted: lot id => the quantity the page showed, as text
  def initialize(proxy:, user:, stamp:, typed: {}, shown: {})
    super(proxy:, typed:, shown:)
    @user, @stamp = user, stamp
  end

  private
    # To draw the page before a write, the household collection of the household the member is in; inside and after one, the
    # account the crossing gave, never read through the user again.
    def source = @source ||= @user.household_collection

    def write
      Household::Crossing.write(user: @user, to: "shared", stamp: @stamp) do |own, household|
        @own, @source = own, household
        yield
      end
    end

    def reread = @proxy = @own.deck_proxies.find(proxy.id)

    def move!(picks) = Loan::Borrowing.new(household: source, borrower: @user, zone: proxy.zone, picks:).call!
end

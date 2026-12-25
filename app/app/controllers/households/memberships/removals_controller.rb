# Spec 122 decisions 4 and 5, the first step of leaving: the confirmation, or the refusal for a household's only manager.
# It writes nothing; `Households::MembershipsController#destroy` leaves, and asks again inside its write.
class Households::Memberships::RemovalsController < ApplicationController
  acts_on_no_collection

  # Renders the question with the reader's own count of copies, or the refusal page to the only manager; a person who is
  # alone has nothing to leave and goes to the household page.
  def new
    leaving = Household::Leaving.new(user: Current.user)
    answer = leaving.check
    return redirect_to(household_path) if answer == :alone

    @only_manager = answer == :only_manager
    @household_name = leaving.household_name
    @copies = Current.user.account.copies_count unless @only_manager # their own, whichever collection the session works in
  end
end

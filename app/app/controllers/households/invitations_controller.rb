# Spec 120 decisions 4 and 6: a manager creates and withdraws their household's invitation code. For anyone else both are a
# 404. The household is the signed-in user's own; nothing in a request names one.
class Households::InvitationsController < ApplicationController
  acts_on_no_collection

  # Create only: a withdrawal asks once, inside its write.
  before_action :require_manager, only: :create

  # A live code is kept, so a double submit changes nothing and says nothing. A full household offers no code and a send
  # is refused, live code or not (spec 174 decision 12); that the household takes no one is the join's to hold, inside its
  # write.
  def create
    # The mode first: with hosted mode off the household is read only inside the write below.
    household = Current.user.membership.household if Hosted.on?
    if household&.full?
      return redirect_to household_path, alert: helpers.full_household_sentence(household.plan), status: :see_other
    end

    # Asked again inside the write, since the person may have stepped down, or joined another household in another tab,
    # after the check above.
    invitation = Household::Invitation.create_or_keep_by!(Current.user)
    raise ActiveRecord::RecordNotFound, "not a manager" unless invitation

    redirect_to household_path, notice: ("Created an invitation code." if invitation.previously_new_record?), status: :see_other
  end

  # Removes the code, live or expired; with none it answers the same.
  def destroy
    raise ActiveRecord::RecordNotFound, "not a manager" unless Household::Invitation.withdraw_by!(Current.user)

    redirect_to household_path, notice: "Withdrew the invitation code.", status: :see_other
  end

  private
    def require_manager
      raise ActiveRecord::RecordNotFound, "not a manager" unless Current.user.membership.manager?
    end
end

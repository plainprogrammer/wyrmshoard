# Spec 122 decisions 3 and 5, the second step of a removal: the confirmation's button. The member is named by a user's id,
# which `Household::Leaving` looks up only among the members of the signed-in user's own household and only for who may
# remove them, so every other id is a 404. Nothing else is read from the request.
class Households::MembersController < ApplicationController
  acts_on_no_collection

  # Removes the member and says so. A member gone, or a manager demoted, since the page was drawn is a 404 with nothing
  # written (spec 122 AC-2.8).
  def destroy
    removed = Household::Leaving.new(user: Current.user).remove!(params[:id])
    redirect_to household_path, notice: "Removed #{removed.name} from the household.", status: :see_other
  end
end

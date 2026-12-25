class Household
  # A role change in a household (spec 130): a manager makes a member a manager, or stops being one.
  class Roles
    # @param user [User] the person acting, who must be signed in as themselves
    def initialize(user:) = @user = user

    # The member the actor may make a manager (spec 130 decision 2).
    def promotable(member_id) = raise(NotImplementedError)

    # Makes a member a manager.
    def promote!(member_id) = raise(NotImplementedError)

    # What stepping down would answer now.
    def check_step_down = raise(NotImplementedError)

    # Stops the actor being a manager.
    def step_down! = raise(NotImplementedError)
  end
end

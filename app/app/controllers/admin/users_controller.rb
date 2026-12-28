class Admin::UsersController < ApplicationController
  include AdminOnly

  before_action :set_user, only: %i[edit update destroy]

  def index
    # One joined read: read apart, a join or a delete that commits between them would leave a user with no household.
    @users = User.eager_load(membership: :household).order(:name).to_a
    # Admin-only cross-account read (spec 004 AC-5.1, spec 131): copies per account, household collections included, in
    # one grouped query.
    @copies = Lot.group(:account_id).sum(:quantity)
    @household_sizes = @users.map { it.membership.household_id }.tally
    @households = Household::Overview.list(@users, copies: @copies)
    @setting = InstanceSetting.current
  end

  def new
    @user = User.new
  end

  def create
    @user = User.new(user_params)
    assign_admin
    if @user.save
      redirect_to admin_users_path, notice: "Added #{@user.name}.", status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    attributes = user_params
    attributes = attributes.except(:password) if attributes[:password].blank?
    @user.assign_attributes(attributes)
    assign_admin
    # The admin vouches when they set a password or the user is an admin, so no admin is ever waiting (spec 175 decision
    # 12). Any other edit confirms nothing.
    @user.unconfirmed_since = nil if attributes.key?(:password) || @user.admin?
    # One write, so a new password is never stored while the sessions it should end stay alive (#571), and the loans a
    # renamed user holds are renamed with them (spec 142 decision 10). Assigning it above made its hash, so none of that time
    # is spent holding the database's write lock.
    saved = User.transaction do
      @user.save.tap do |valid|
        next unless valid

        @user.end_sessions! if attributes.key?(:password)
        Loan.relabel!(@user) if @user.saved_change_to_name?
      end
    end

    if saved
      redirect_to admin_users_path, notice: "Saved.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    if @user == Current.user
      redirect_to admin_users_path, alert: "You can't delete your own account.", status: :see_other
    elsif @user.destroy
      redirect_to admin_users_path, notice: "Deleted #{@user.name}'s account.", status: :see_other
    else
      refuse_the_delete
    end
  end

  private
    def set_user = @user = User.find(params[:id])

    # The removal page offers no button for a household's only manager (spec 120 decision 14) or for the only member of one
    # whose collection holds something (spec 123 decision 11), so this answers a delete that arrives anyway. Any other
    # refusal of the model raises, as `destroy!` would.
    #
    # The words are read after the model's transaction has ended, so by then neither rule may hold (#577): the model's
    # error says it was one of the two, and the admin is asked to try again. The delete isn't tried again here, since that
    # could delete what the admin was never shown, a household that has lost its other member for one.
    def refuse_the_delete
      others = @user.members_stranded_by_delete
      sentence = if others.any?
        helpers.stranded_household_sentence(@user, others)
      elsif @user.household_collection_stranded_by_delete?
        helpers.stranded_collection_sentence(@user)
      elsif @user.errors[:base].any?
        helpers.changed_household_sentence(@user)
      end
      raise ActiveRecord::RecordNotDestroyed.new("Failed to destroy the user", @user) unless sentence

      redirect_to admin_users_path, alert: sentence, status: :see_other
    end

    def user_params = params.expect(user: %i[name email_address password])

    def assign_admin
      @user.admin = params[:user][:admin] == "1" if params[:user]&.key?(:admin)
    end
end

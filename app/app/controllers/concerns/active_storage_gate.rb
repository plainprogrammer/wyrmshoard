# Active Storage's routes are public by default. They are gated app-wide (spec 028 decision 8, ADR 0022):
# - direct-upload creation and the disk service's upload PUT answer 404 until a feature needs them (that feature defines
#   its owner rule, quota and clean-up);
# - every other action needs a sign-in;
# - every action that reads a blob needs an original blob that a record of the working collection holds, and a record that
#   is a member's own (it answers `user_id`) must be the signed-in user's, since the household collection is shared (spec
#   123 decision 9). Variant records and preview images are not authorised yet: the first image feature extends ownership
#   to them (ADR 0022).
module ActiveStorageGate
  extend ActiveSupport::Concern

  included do
    before_action :refuse_uploads, prepend: true
    include Authentication
    before_action :require_blob_owner

    # Active Storage's controllers don't see the application's route helpers directly.
    def request_authentication = redirect_to(main_app.new_session_path)
    private :request_authentication
  end

  private
    def refuse_uploads
      head :not_found if (controller_name == "direct_uploads" && action_name == "create") || (controller_name == "disk" && action_name == "update")
    end

    def require_blob_owner
      blob = gated_blob
      head :not_found unless blob && Current.account && owned_by_reader?(blob)
    end

    def gated_blob
      if params[:encoded_key]
        key = ActiveStorage.verifier.verified(params[:encoded_key], purpose: :blob_key)&.with_indifferent_access&.dig(:key)
        ActiveStorage::Blob.find_by(key:) if key
      else
        ActiveStorage::Blob.find_signed(params[:signed_id] || params[:signed_blob_id])
      end
    end

    def owned_by_reader?(blob) = blob.attachments.includes(:record).any? { readers?(it.record) }

    # A record that answers account_id with the working collection's and, when it also answers user_id, the signed-in
    # user's. A record without an account is served to no one.
    def readers?(record)
      record.respond_to?(:account_id) && record.account_id == Current.account.id &&
        (!record.respond_to?(:user_id) || record.user_id == Current.user.id)
    end
end

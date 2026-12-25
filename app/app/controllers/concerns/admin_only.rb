# Admin pages and actions are invisible to everyone else (spec 004 AC-5.6).
module AdminOnly
  extend ActiveSupport::Concern

  included do
    acts_on_no_collection # an admin page reads and writes no collection (spec 123 decision 7)
    before_action { raise ActiveRecord::RecordNotFound unless Current.user&.admin? }
  end
end

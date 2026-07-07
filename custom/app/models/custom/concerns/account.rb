module Custom::Concerns::Account
  extend ActiveSupport::Concern

  included do
    has_many :custom_concierge_assistants,
             class_name: 'Custom::Concierge::Assistant', dependent: :destroy_async
  end
end

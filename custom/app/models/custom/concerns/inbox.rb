module Custom::Concerns::Inbox
  extend ActiveSupport::Concern

  included do
    has_one :concierge_assistant_inbox,
            class_name: 'Custom::Concierge::AssistantInbox',
            dependent: :destroy
    has_one :concierge_assistant,
            through: :concierge_assistant_inbox,
            source: :assistant
  end
end

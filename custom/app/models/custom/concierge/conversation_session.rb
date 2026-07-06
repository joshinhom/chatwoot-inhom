class Custom::Concierge::ConversationSession < ApplicationRecord
  self.table_name = 'custom_concierge_conversation_sessions'

  belongs_to :account
  belongs_to :assistant, class_name: 'Custom::Concierge::Assistant'
  belongs_to :conversation

  enum status: { active: 0, resolved: 1, handed_off: 2, failed: 3 }
end

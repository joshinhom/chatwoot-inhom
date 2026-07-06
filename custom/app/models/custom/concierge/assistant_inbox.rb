class Custom::Concierge::AssistantInbox < ApplicationRecord
  self.table_name = 'custom_concierge_assistant_inboxes'

  belongs_to :assistant, class_name: 'Custom::Concierge::Assistant'
  belongs_to :inbox
end

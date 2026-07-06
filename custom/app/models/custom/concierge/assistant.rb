class Custom::Concierge::Assistant < ApplicationRecord
  self.table_name = 'custom_concierge_assistants'

  belongs_to :account

  has_many :assistant_inboxes, class_name: 'Custom::Concierge::AssistantInbox',
                                foreign_key: :assistant_id, dependent: :destroy
  has_many :inboxes, through: :assistant_inboxes

  validates :name, presence: true
end

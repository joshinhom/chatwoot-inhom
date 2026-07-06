class Custom::Concierge::Assistant < ApplicationRecord
  self.table_name = 'custom_concierge_assistants'

  belongs_to :account

  validates :name, presence: true
end

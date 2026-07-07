class Custom::Concierge::Response < ApplicationRecord
  self.table_name = 'custom_concierge_responses'

  has_neighbors :embedding

  belongs_to :account
  belongs_to :assistant, class_name: 'Custom::Concierge::Assistant'
  belongs_to :documentable, polymorphic: true, optional: true

  enum status: { pending: 0, approved: 1 }

  validates :question, :answer, presence: true
end

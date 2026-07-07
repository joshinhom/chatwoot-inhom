class Custom::Concierge::Document < ApplicationRecord
  self.table_name = 'custom_concierge_documents'

  belongs_to :account
  belongs_to :assistant, class_name: 'Custom::Concierge::Assistant'
  has_many :responses, as: :documentable,
                        class_name: 'Custom::Concierge::Response', dependent: :destroy_async

  enum status: { in_progress: 0, available: 1, failed: 2 }

  # A document is sourced either from a URL (fetched) or from pasted text (content
  # supplied directly). Require external_link only when no pasted content is given.
  validates :external_link, presence: true, unless: -> { content.present? }
end

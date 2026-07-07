class MakeCustomConciergeDocumentsExternalLinkNullable < ActiveRecord::Migration[7.0]
  def change
    change_column_null :custom_concierge_documents, :external_link, true
  end
end

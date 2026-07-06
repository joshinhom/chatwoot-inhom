class CreateCustomConciergeDocuments < ActiveRecord::Migration[7.0]
  def change
    create_table :custom_concierge_documents do |t|
      t.bigint :account_id, null: false
      t.bigint :assistant_id, null: false
      t.string :external_link, null: false
      t.string :name
      t.text :content
      t.integer :status, null: false, default: 0
      t.timestamps
    end
    add_index :custom_concierge_documents, :assistant_id
    add_index :custom_concierge_documents, %i[assistant_id external_link], unique: true,
                                                                            name: 'index_cc_documents_on_assistant_id_and_external_link'
  end
end

class CreateCustomConciergeResponses < ActiveRecord::Migration[7.0]
  def change
    enable_extension 'vector' unless extension_enabled?('vector')

    create_table :custom_concierge_responses do |t|
      t.bigint :account_id, null: false
      t.bigint :assistant_id, null: false
      t.text :question, null: false
      t.text :answer, null: false
      t.integer :status, null: false, default: 0
      t.references :documentable, polymorphic: true, null: true
      t.column :embedding, :vector, limit: 1536
      t.timestamps
    end
    add_index :custom_concierge_responses, :assistant_id
  end
end

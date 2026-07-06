class CreateCustomConciergeAssistants < ActiveRecord::Migration[7.0]
  def change
    create_table :custom_concierge_assistants do |t|
      t.bigint :account_id, null: false
      t.string :name, null: false
      t.text :description
      t.jsonb :config, null: false, default: {}
      t.timestamps
    end
    add_index :custom_concierge_assistants, :account_id
  end
end

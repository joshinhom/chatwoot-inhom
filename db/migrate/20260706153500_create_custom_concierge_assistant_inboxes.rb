class CreateCustomConciergeAssistantInboxes < ActiveRecord::Migration[7.0]
  def change
    create_table :custom_concierge_assistant_inboxes do |t|
      t.bigint :assistant_id, null: false
      t.bigint :inbox_id, null: false
      t.timestamps
    end
    add_index :custom_concierge_assistant_inboxes, :assistant_id
    add_index :custom_concierge_assistant_inboxes, :inbox_id, unique: true
  end
end

class CreateCustomConciergeConversationSessions < ActiveRecord::Migration[7.0]
  def change
    create_table :custom_concierge_conversation_sessions do |t|
      t.bigint :account_id, null: false
      t.bigint :assistant_id, null: false
      t.bigint :conversation_id, null: false
      t.integer :status, null: false, default: 0
      t.timestamps
    end
    add_index :custom_concierge_conversation_sessions, :conversation_id, unique: true
  end
end

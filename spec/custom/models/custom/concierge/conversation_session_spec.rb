require 'rails_helper'

RSpec.describe Custom::Concierge::ConversationSession, type: :model do
  it 'defaults to active' do
    account = create(:account)
    assistant = create(:custom_concierge_assistant, account: account)
    conversation = create(:conversation, account: account)
    session = described_class.create!(account: account, assistant: assistant, conversation: conversation)
    expect(session.status).to eq('active')
  end
end

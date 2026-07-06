require 'rails_helper'

RSpec.describe Custom::Concierge::ResponseJob, type: :job do
  let(:account) { create(:account) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, status: :pending) }
  let(:message) { create(:message, account: account, inbox: inbox, conversation: conversation, message_type: :incoming) }

  before do
    create(:installation_config, name: 'CAPTAIN_OPEN_AI_API_KEY', value: 'test-key')
    Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox)
  end

  it 'posts the AI reply' do
    allow_any_instance_of(Custom::Concierge::ResponseBuilderService).to receive(:generate)
      .and_return({ reply: 'Hello', handoff: false, handoff_summary: nil })
    expect { described_class.perform_now(message.id) }
      .to change { conversation.messages.outgoing.count }.by(1)
    expect(conversation.messages.outgoing.last.content).to eq('Hello')
  end

  it 'creates a private note and hands off when flagged' do
    allow_any_instance_of(Custom::Concierge::ResponseBuilderService).to receive(:generate)
      .and_return({ reply: 'Sure', handoff: true, handoff_summary: 'wants pricing' })
    described_class.perform_now(message.id)
    expect(conversation.messages.where(private: true).last.content).to include('wants pricing')
    expect(conversation.reload).not_to be_pending
  end

  it 'hands off without reply on failure' do
    allow_any_instance_of(Custom::Concierge::ResponseBuilderService).to receive(:generate)
      .and_raise(StandardError)
    described_class.perform_now(message.id)
    expect(conversation.reload).not_to be_pending
  end
end

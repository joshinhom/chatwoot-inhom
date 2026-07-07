require 'rails_helper'

RSpec.describe Custom::Concierge::FaqLearningJob, type: :job do
  let(:account) { create(:account) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }

  before do
    create(:installation_config, name: 'CAPTAIN_OPEN_AI_API_KEY', value: 'test-key')
    Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox)
    create(:message, account: account, inbox: inbox, conversation: conversation,
                      message_type: :incoming, content: 'How much is it?')
    allow_any_instance_of(Custom::Concierge::FaqExtractorService)
      .to receive(:call).and_return([{ question: 'Price?', answer: '100' }])
  end

  it 'creates pending responses without embeddings' do
    expect { described_class.perform_now(conversation.id) }
      .to change { assistant.responses.pending.count }.by(1)
    expect(assistant.responses.pending.last.embedding).to be_nil
  end

  it 'returns early when the inbox has no concierge assistant' do
    other_inbox = create(:inbox, account: account)
    other_conversation = create(:conversation, account: account, inbox: other_inbox)
    create(:message, account: account, inbox: other_inbox, conversation: other_conversation,
                      message_type: :incoming, content: 'Hi')

    expect { described_class.perform_now(other_conversation.id) }
      .not_to change(Custom::Concierge::Response, :count)
  end

  it 're-raises when the LLM is not configured (fail loud on systemic config error)' do
    InstallationConfig.find_by(name: 'CAPTAIN_OPEN_AI_API_KEY').destroy!
    allow_any_instance_of(Custom::Concierge::FaqExtractorService).to receive(:call).and_call_original

    expect { described_class.perform_now(conversation.id) }
      .to raise_error(Custom::Concierge::LlmClient::NotConfiguredError)
  end

  it 'logs and swallows a per-conversation extraction error' do
    allow_any_instance_of(Custom::Concierge::FaqExtractorService).to receive(:call).and_raise(StandardError, 'boom')

    expect { described_class.perform_now(conversation.id) }.not_to raise_error
  end
end

require 'rails_helper'

RSpec.describe Custom::ConciergeListener do
  let(:listener) { described_class.instance }
  let(:account) { create(:account) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox) }

  describe '#conversation_resolved' do
    it 'enqueues the FAQ learning job when the inbox has a concierge assistant' do
      Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox)
      event = Events::Base.new('conversation.resolved', Time.zone.now, conversation: conversation)

      expect(Custom::Concierge::FaqLearningJob).to receive(:perform_later).with(conversation.id)
      listener.conversation_resolved(event)
    end

    it 'does nothing when the inbox has no concierge assistant' do
      event = Events::Base.new('conversation.resolved', Time.zone.now, conversation: conversation)

      expect(Custom::Concierge::FaqLearningJob).not_to receive(:perform_later)
      listener.conversation_resolved(event)
    end
  end

  it 'is registered on the async dispatcher' do
    expect(AsyncDispatcher.new.listeners).to include(described_class.instance)
  end
end

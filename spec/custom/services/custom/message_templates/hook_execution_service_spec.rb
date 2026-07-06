require 'rails_helper'

RSpec.describe MessageTemplates::HookExecutionService do
  let(:account) { create(:account) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, status: :pending) }

  before { Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox) }

  it 'enqueues response job for incoming message on pending conversation' do
    # message creation itself fires this hook via Message#after_create_commit,
    # so we allow that first call and then assert the explicit call under test.
    allow(Custom::Concierge::ResponseJob).to receive(:perform_later)
    message = create(:message, account: account, inbox: inbox,
                               conversation: conversation, message_type: :incoming)

    expect(Custom::Concierge::ResponseJob).to receive(:perform_later).with(message.id)
    described_class.new(message: message).perform
  end

  it 'does not enqueue when inbox has no assistant' do
    other_inbox = create(:inbox, account: account)
    other_conv = create(:conversation, account: account, inbox: other_inbox, status: :pending)
    allow(Custom::Concierge::ResponseJob).to receive(:perform_later)
    message = create(:message, account: account, inbox: other_inbox,
                               conversation: other_conv, message_type: :incoming)

    expect(Custom::Concierge::ResponseJob).not_to receive(:perform_later)
    described_class.new(message: message).perform
  end
end

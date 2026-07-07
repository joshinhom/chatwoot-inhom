require 'rails_helper'

RSpec.describe Custom::Concierge::AssistantInbox, type: :model do
  let(:account) { create(:account) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }

  it 'links an assistant to an inbox' do
    link = described_class.create!(assistant: assistant, inbox: inbox)
    expect(assistant.reload.inboxes).to include(inbox)
    expect(inbox.reload.concierge_assistant).to eq(assistant)
    expect(link).to be_persisted
  end

  it 'enforces one assistant per inbox' do
    described_class.create!(assistant: assistant, inbox: inbox)
    other = create(:custom_concierge_assistant, account: account)
    expect { described_class.create!(assistant: other, inbox: inbox) }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end
end

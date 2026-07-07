require 'rails_helper'

RSpec.describe Custom::Concierge::DocumentIngestionJob, type: :job do
  let(:document) { create(:custom_concierge_document) }

  before do
    create(:installation_config, name: 'CAPTAIN_OPEN_AI_API_KEY', value: 'test-key')
    allow_any_instance_of(Custom::Concierge::PageFetcherService)
      .to receive(:call).and_return('clean text')
    allow_any_instance_of(Custom::Concierge::FaqExtractorService)
      .to receive(:call).and_return([{ question: 'Q', answer: 'A' }])
    allow_any_instance_of(Custom::Concierge::LlmClient)
      .to receive(:embed).and_return(Array.new(1536, 0.1))
  end

  it 'ingests content into approved responses and marks available' do
    expect { described_class.perform_now(document.id) }
      .to change { document.assistant.responses.approved.count }.by(1)
    expect(document.reload).to be_available
  end

  it 'ingests a pasted-text document from its content without fetching a URL' do
    text_document = create(:custom_concierge_document, external_link: nil, content: 'pasted knowledge')
    expect_any_instance_of(Custom::Concierge::PageFetcherService).not_to receive(:call)
    expect(Custom::Concierge::FaqExtractorService).to receive(:new)
      .with('pasted knowledge', anything).and_call_original

    expect { described_class.perform_now(text_document.id) }
      .to change { text_document.assistant.responses.approved.count }.by(1)
    expect(text_document.reload).to be_available
  end

  it 'marks failed when fetching raises' do
    allow_any_instance_of(Custom::Concierge::PageFetcherService)
      .to receive(:call).and_raise(StandardError)
    described_class.perform_now(document.id)
    expect(document.reload).to be_failed
  end

  it 're-raises and does not mark failed when the LLM client is not configured' do
    allow(Custom::Concierge::LlmClient).to receive(:new)
      .and_raise(Custom::Concierge::LlmClient::NotConfiguredError)

    expect { described_class.perform_now(document.id) }
      .to raise_error(Custom::Concierge::LlmClient::NotConfiguredError)
    expect(document.reload).to be_in_progress
  end
end

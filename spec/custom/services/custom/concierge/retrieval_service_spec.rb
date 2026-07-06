require 'rails_helper'

RSpec.describe Custom::Concierge::RetrievalService do
  let(:assistant) { create(:custom_concierge_assistant) }
  let(:llm) { instance_double(Custom::Concierge::LlmClient, embed: Array.new(1536, 0.1)) }

  it 'returns only approved responses of the assistant' do
    approved = create(:custom_concierge_response, assistant: assistant,
                                                  status: :approved, embedding: Array.new(1536, 0.1))
    create(:custom_concierge_response, assistant: assistant, status: :pending,
                                       embedding: Array.new(1536, 0.1))

    result = described_class.new(assistant, llm).top_matches('q', limit: 5)

    expect(result).to include(approved)
    expect(result.select(&:pending?)).to be_empty
  end

  it 'excludes approved responses belonging to a different assistant' do
    other_assistant = create(:custom_concierge_assistant)
    create(:custom_concierge_response, assistant: other_assistant,
                                       status: :approved, embedding: Array.new(1536, 0.1))
    own_match = create(:custom_concierge_response, assistant: assistant,
                                                   status: :approved, embedding: Array.new(1536, 0.1))

    result = described_class.new(assistant, llm).top_matches('q', limit: 5)

    expect(result).to contain_exactly(own_match)
  end

  it 'embeds the query via the llm client' do
    expect(llm).to receive(:embed).with('what is the price?').and_return(Array.new(1536, 0.1))

    described_class.new(assistant, llm).top_matches('what is the price?', limit: 5)
  end

  it 'limits the number of results' do
    create_list(:custom_concierge_response, 3, assistant: assistant,
                                               status: :approved, embedding: Array.new(1536, 0.1))

    result = described_class.new(assistant, llm).top_matches('q', limit: 2)

    expect(result.size).to eq(2)
  end
end

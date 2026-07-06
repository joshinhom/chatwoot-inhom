require 'rails_helper'

RSpec.describe Custom::Concierge::ResponseBuilderService do
  let(:assistant) do
    create(:custom_concierge_assistant, config: { 'product_name' => 'Pkg',
                                                  'instructions' => 'Be concise.',
                                                  'handoff_message' => 'Connecting you to a human.' })
  end
  let(:llm) { instance_double(Custom::Concierge::LlmClient) }

  before do
    allow_any_instance_of(Custom::Concierge::RetrievalService)
      .to receive(:top_matches).and_return([])
    allow(llm).to receive(:embed).and_return(Array.new(1536, 0.1))
  end

  it 'returns a normalized result hash from string-keyed llm output' do
    allow(llm).to receive(:chat).and_return(
      { 'reply' => 'Hi', 'handoff' => true, 'handoff_summary' => 'wants a demo' }
    )

    result = described_class.new(assistant: assistant,
                                 history: [{ role: :user, content: 'hello' }],
                                 llm: llm).generate

    expect(result[:reply]).to eq('Hi')
    expect(result[:handoff]).to be(true)
    expect(result[:handoff_summary]).to eq('wants a demo')
  end

  it 'normalizes symbol-keyed llm output' do
    allow(llm).to receive(:chat).and_return(
      { reply: 'Hello there', handoff: false, handoff_summary: nil }
    )

    result = described_class.new(assistant: assistant,
                                 history: [{ role: :user, content: 'hello' }],
                                 llm: llm).generate

    expect(result[:reply]).to eq('Hello there')
    expect(result[:handoff]).to be(false)
    expect(result[:handoff_summary]).to be_nil
  end

  it 'defaults handoff to false when the llm omits it' do
    allow(llm).to receive(:chat).and_return({ 'reply' => 'ok' })

    result = described_class.new(assistant: assistant,
                                 history: [{ role: :user, content: 'hello' }],
                                 llm: llm).generate

    expect(result[:handoff]).to be(false)
  end

  it 'passes the assistant config and retrieved knowledge into the system prompt' do
    match = build_stubbed(:custom_concierge_response, question: 'What is the price?', answer: '$10/mo')
    allow_any_instance_of(Custom::Concierge::RetrievalService)
      .to receive(:top_matches).and_return([match])

    expect(llm).to receive(:chat) do |args|
      expect(args[:system]).to include('Pkg')
      expect(args[:system]).to include('Be concise.')
      expect(args[:system]).to include('What is the price?')
      expect(args[:system]).to include('$10/mo')
      expect(args[:system]).to include('Connecting you to a human.')
      expect(args[:schema]).to eq(Custom::Concierge::ResponseBuilderService::ReplySchema)
      { 'reply' => 'It costs $10/mo', 'handoff' => false, 'handoff_summary' => nil }
    end

    described_class.new(assistant: assistant,
                        history: [{ role: :user, content: 'How much does it cost?' }],
                        llm: llm).generate
  end

  it 'embeds the last user message for retrieval' do
    retrieval = instance_double(Custom::Concierge::RetrievalService, top_matches: [])
    allow(Custom::Concierge::RetrievalService).to receive(:new).and_return(retrieval)
    allow(llm).to receive(:chat).and_return({ 'reply' => 'ok' })

    history = [
      { role: :user, content: 'first question' },
      { role: :assistant, content: 'an answer' },
      { role: :user, content: 'second question' }
    ]

    described_class.new(assistant: assistant, history: history, llm: llm).generate

    expect(retrieval).to have_received(:top_matches).with('second question')
  end
end

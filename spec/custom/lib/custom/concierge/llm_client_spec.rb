require 'rails_helper'

RSpec.describe Custom::Concierge::LlmClient do
  let(:client) { described_class.new(api_key: 'test-key') }

  describe '#embed' do
    it 'returns an embedding vector' do
      fake = instance_double(RubyLLM::Embedding, vectors: Array.new(1536, 0.1))
      allow(RubyLLM).to receive(:embed).with('hello', model: described_class::EMBEDDING_MODEL).and_return(fake)

      expect(client.embed('hello').length).to eq(1536)
    end
  end

  describe '#chat' do
    it 'returns the parsed structured result' do
      schema = Class.new(RubyLLM::Schema) do
        string :answer
      end
      fake_chat = instance_double(RubyLLM::Chat)
      fake_response = instance_double(RubyLLM::Message, content: { 'answer' => 'hi' })

      allow(RubyLLM).to receive(:chat).with(model: described_class::CHAT_MODEL).and_return(fake_chat)
      allow(fake_chat).to receive(:with_instructions).with('be nice').and_return(fake_chat)
      allow(fake_chat).to receive(:with_schema).with(schema).and_return(fake_chat)
      allow(fake_chat).to receive(:add_message).with(role: 'user', content: 'hello')
      allow(fake_chat).to receive(:complete).and_return(fake_response)

      result = client.chat(system: 'be nice', messages: [{ role: 'user', content: 'hello' }], schema: schema)

      expect(result).to eq({ 'answer' => 'hi' })
    end
  end

  describe 'when the API key is missing' do
    before { allow(InstallationConfig).to receive(:find_by).with(name: 'CAPTAIN_OPEN_AI_API_KEY').and_return(nil) }

    it 'raises NotConfiguredError on initialize' do
      expect { described_class.new }.to raise_error(described_class::NotConfiguredError)
    end
  end
end

require 'rails_helper'

RSpec.describe 'Captain Playground API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }

  before do
    create(:installation_config, name: 'CAPTAIN_OPEN_AI_API_KEY', value: 'test-key')
  end

  describe 'POST /api/v1/accounts/:account_id/captain/assistants/:id/playground' do
    it 'returns an AI reply without creating conversations or messages' do
      allow_any_instance_of(Custom::Concierge::ResponseBuilderService).to receive(:generate)
        .and_return({ reply: 'Test reply', handoff: false, handoff_summary: nil })

      expect do
        post "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/playground",
             params: { message_content: 'hi', message_history: [] },
             headers: admin.create_new_auth_token, as: :json
      end.to not_change(Conversation, :count).and(not_change(Message, :count))

      expect(response).to have_http_status(:success)
      # The frontend AssistantPlayground.vue reads `response` and `agent_name`.
      expect(response.parsed_body['response']).to eq('Test reply')
      expect(response.parsed_body['agent_name']).to eq(assistant.name)
      expect(response.parsed_body['handoff']).to eq(false)
      expect(response.parsed_body['handoff_summary']).to be_nil
    end

    it 'allows a non-admin agent to use the playground' do
      allow_any_instance_of(Custom::Concierge::ResponseBuilderService).to receive(:generate)
        .and_return({ reply: 'Test reply', handoff: false, handoff_summary: nil })

      post "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/playground",
           params: { message_content: 'hi', message_history: [] },
           headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:success)
      expect(response.parsed_body['response']).to eq('Test reply')
    end

    it 'builds history from message_history plus the final user message' do
      builder = instance_double(Custom::Concierge::ResponseBuilderService,
                                 generate: { reply: 'ok', handoff: false, handoff_summary: nil })
      expect(Custom::Concierge::ResponseBuilderService).to receive(:new) do |args|
        expect(args[:assistant]).to eq(assistant)
        expect(args[:history]).to eq(
          [
            { role: 'user', content: 'previous question' },
            { role: 'assistant', content: 'previous answer' },
            { role: 'user', content: 'new question' }
          ]
        )
        builder
      end

      post "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/playground",
           params: {
             message_content: 'new question',
             message_history: [
               { role: 'user', content: 'previous question' },
               { role: 'assistant', content: 'previous answer' }
             ]
           },
           headers: admin.create_new_auth_token, as: :json
    end
  end
end

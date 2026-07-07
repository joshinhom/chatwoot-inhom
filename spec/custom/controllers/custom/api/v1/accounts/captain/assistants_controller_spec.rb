require 'rails_helper'

RSpec.describe 'Captain Assistants API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }

  describe 'GET /api/v1/accounts/:account_id/captain/assistants' do
    it 'returns the account assistants' do
      assistant = create(:custom_concierge_assistant, account: account)
      get "/api/v1/accounts/#{account.id}/captain/assistants",
          headers: admin.create_new_auth_token
      expect(response).to have_http_status(:success)
      body = response.parsed_body
      ids = body['payload'].map { |a| a['id'] }
      expect(ids).to include(assistant.id)
      expect(body['meta']).to be_present
    end

    it 'allows a non-admin agent to list assistants' do
      assistant = create(:custom_concierge_assistant, account: account)
      get "/api/v1/accounts/#{account.id}/captain/assistants",
          headers: agent.create_new_auth_token
      expect(response).to have_http_status(:success)
      ids = response.parsed_body['payload'].map { |a| a['id'] }
      expect(ids).to include(assistant.id)
    end
  end

  describe 'GET /api/v1/accounts/:account_id/captain/assistants/:id' do
    it 'returns the assistant' do
      assistant = create(:custom_concierge_assistant, account: account)
      get "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}",
          headers: admin.create_new_auth_token
      expect(response).to have_http_status(:success)
      expect(response.parsed_body['id']).to eq(assistant.id)
    end

    it 'allows a non-admin agent to show an assistant' do
      assistant = create(:custom_concierge_assistant, account: account)
      get "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}",
          headers: agent.create_new_auth_token
      expect(response).to have_http_status(:success)
    end
  end

  describe 'POST .../captain/assistants' do
    it 'creates an assistant' do
      params = { assistant: { name: 'Sales', description: 'd',
                              config: { product_name: 'Pkg' } } }
      expect do
        post "/api/v1/accounts/#{account.id}/captain/assistants",
             params: params, headers: admin.create_new_auth_token
      end.to change(Custom::Concierge::Assistant, :count).by(1)
      expect(response).to have_http_status(:success)
      expect(response.parsed_body['config']['product_name']).to eq('Pkg')
    end

    it 'forbids a non-admin agent from creating an assistant' do
      params = { assistant: { name: 'Sales', description: 'd',
                              config: { product_name: 'Pkg' } } }
      expect do
        post "/api/v1/accounts/#{account.id}/captain/assistants",
             params: params, headers: agent.create_new_auth_token
      end.not_to change(Custom::Concierge::Assistant, :count)
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'PUT .../captain/assistants/:id' do
    it 'updates the assistant' do
      assistant = create(:custom_concierge_assistant, account: account)
      put "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}",
          params: { assistant: { name: 'Updated' } }, headers: admin.create_new_auth_token
      expect(response).to have_http_status(:success)
      expect(response.parsed_body['name']).to eq('Updated')
    end

    it 'forbids a non-admin agent from updating an assistant' do
      assistant = create(:custom_concierge_assistant, account: account)
      put "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}",
          params: { assistant: { name: 'Updated' } }, headers: agent.create_new_auth_token
      expect(response).to have_http_status(:unauthorized)
      expect(assistant.reload.name).not_to eq('Updated')
    end
  end

  describe 'DELETE .../captain/assistants/:id' do
    it 'destroys the assistant' do
      assistant = create(:custom_concierge_assistant, account: account)
      expect do
        delete "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}",
               headers: admin.create_new_auth_token
      end.to change(Custom::Concierge::Assistant, :count).by(-1)
      expect(response).to have_http_status(:success)
    end

    it 'forbids a non-admin agent from destroying an assistant' do
      assistant = create(:custom_concierge_assistant, account: account)
      expect do
        delete "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}",
               headers: agent.create_new_auth_token
      end.not_to change(Custom::Concierge::Assistant, :count)
      expect(response).to have_http_status(:unauthorized)
    end
  end
end

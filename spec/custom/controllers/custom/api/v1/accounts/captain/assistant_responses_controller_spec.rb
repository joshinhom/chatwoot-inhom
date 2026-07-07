require 'rails_helper'

RSpec.describe 'Captain Assistant Responses API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }

  it 'lists pending responses filtered by status' do
    create(:custom_concierge_response, account: account, assistant: assistant, status: :pending)
    get "/api/v1/accounts/#{account.id}/captain/assistant_responses",
        params: { assistant_id: assistant.id, status: 'pending' },
        headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response.parsed_body['payload'].size).to eq(1)
  end

  it 'filters responses by search' do
    create(:custom_concierge_response, account: account, assistant: assistant, question: 'What is the price?')
    create(:custom_concierge_response, account: account, assistant: assistant, question: 'Where are you located?')
    get "/api/v1/accounts/#{account.id}/captain/assistant_responses",
        params: { search: 'price' }, headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response.parsed_body['payload'].size).to eq(1)
  end

  it 'shows a response' do
    response_record = create(:custom_concierge_response, account: account, assistant: assistant)
    get "/api/v1/accounts/#{account.id}/captain/assistant_responses/#{response_record.id}",
        headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response.parsed_body['id']).to eq(response_record.id)
  end

  it 'allows a non-admin agent to list and show responses' do
    response_record = create(:custom_concierge_response, account: account, assistant: assistant, status: :pending)
    get "/api/v1/accounts/#{account.id}/captain/assistant_responses",
        params: { assistant_id: assistant.id }, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)

    get "/api/v1/accounts/#{account.id}/captain/assistant_responses/#{response_record.id}",
        headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)
  end

  it 'edits question/answer without approving' do
    response_record = create(:custom_concierge_response, account: account, assistant: assistant, status: :pending)
    put "/api/v1/accounts/#{account.id}/captain/assistant_responses/#{response_record.id}",
        params: { assistant_response: { question: 'Updated question?' } },
        headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response_record.reload.question).to eq('Updated question?')
    expect(response_record).to be_pending
    expect(response_record.embedding).to be_nil
  end

  it 'forbids a non-admin agent from updating (approving) a response' do
    response_record = create(:custom_concierge_response, account: account, assistant: assistant, status: :pending)
    put "/api/v1/accounts/#{account.id}/captain/assistant_responses/#{response_record.id}",
        params: { assistant_response: { status: 'approved' } },
        headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    expect(response_record.reload).to be_pending
  end

  it 'approves a response and computes embedding' do
    create(:installation_config, name: 'CAPTAIN_OPEN_AI_API_KEY', value: 'test-key')
    response_record = create(:custom_concierge_response, account: account, assistant: assistant, status: :pending)
    allow_any_instance_of(Custom::Concierge::LlmClient).to receive(:embed).and_return(Array.new(1536, 0.1))
    put "/api/v1/accounts/#{account.id}/captain/assistant_responses/#{response_record.id}",
        params: { assistant_response: { status: 'approved' } },
        headers: admin.create_new_auth_token
    expect(response_record.reload).to be_approved
    expect(response_record.embedding).to be_present
  end

  it 'does not recompute embedding when already approved' do
    response_record = create(:custom_concierge_response, account: account, assistant: assistant, status: :approved)
    expect(Custom::Concierge::LlmClient).not_to receive(:new)
    put "/api/v1/accounts/#{account.id}/captain/assistant_responses/#{response_record.id}",
        params: { assistant_response: { status: 'approved', answer: 'Still 100' } },
        headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response_record.reload.answer).to eq('Still 100')
  end

  it 'destroys a response' do
    response_record = create(:custom_concierge_response, account: account, assistant: assistant)
    expect do
      delete "/api/v1/accounts/#{account.id}/captain/assistant_responses/#{response_record.id}",
             headers: admin.create_new_auth_token
    end.to change(Custom::Concierge::Response, :count).by(-1)
    expect(response).to have_http_status(:success)
  end

  it 'forbids a non-admin agent from destroying a response' do
    response_record = create(:custom_concierge_response, account: account, assistant: assistant)
    expect do
      delete "/api/v1/accounts/#{account.id}/captain/assistant_responses/#{response_record.id}",
             headers: agent.create_new_auth_token
    end.not_to change(Custom::Concierge::Response, :count)
    expect(response).to have_http_status(:unauthorized)
  end
end

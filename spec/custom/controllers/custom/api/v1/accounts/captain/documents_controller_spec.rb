require 'rails_helper'

RSpec.describe 'Captain Documents API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }

  it 'creates a document and enqueues ingestion' do
    expect(Custom::Concierge::DocumentIngestionJob).to receive(:perform_later)
    post "/api/v1/accounts/#{account.id}/captain/documents",
         params: { document: { assistant_id: assistant.id, external_link: 'https://example.com/x' } },
         headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(Custom::Concierge::Document.count).to eq(1)
  end

  it 'creates a pasted-text document (no URL) and enqueues ingestion' do
    expect(Custom::Concierge::DocumentIngestionJob).to receive(:perform_later)
    post "/api/v1/accounts/#{account.id}/captain/documents",
         params: { document: { assistant_id: assistant.id, name: 'Pricing notes',
                               content: 'Our basic plan is $10/month.' } },
         headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    doc = Custom::Concierge::Document.last
    expect(doc.external_link).to be_nil
    expect(doc.content).to eq('Our basic plan is $10/month.')
  end

  it 'forbids a non-admin agent from creating a document' do
    expect do
      post "/api/v1/accounts/#{account.id}/captain/documents",
           params: { document: { assistant_id: assistant.id, external_link: 'https://example.com/x' } },
           headers: agent.create_new_auth_token
    end.not_to change(Custom::Concierge::Document, :count)
    expect(response).to have_http_status(:unauthorized)
  end

  it 'lists documents filtered by assistant' do
    create(:custom_concierge_document, account: account, assistant: assistant)
    get "/api/v1/accounts/#{account.id}/captain/documents",
        params: { assistant_id: assistant.id }, headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
  end

  it 'allows a non-admin agent to list and show documents' do
    document = create(:custom_concierge_document, account: account, assistant: assistant)
    get "/api/v1/accounts/#{account.id}/captain/documents",
        params: { assistant_id: assistant.id }, headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)

    get "/api/v1/accounts/#{account.id}/captain/documents/#{document.id}",
        headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)
  end

  it 'shows a document' do
    document = create(:custom_concierge_document, account: account, assistant: assistant)
    get "/api/v1/accounts/#{account.id}/captain/documents/#{document.id}",
        headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(response.parsed_body['id']).to eq(document.id)
  end

  it 'destroys a document' do
    document = create(:custom_concierge_document, account: account, assistant: assistant)
    expect do
      delete "/api/v1/accounts/#{account.id}/captain/documents/#{document.id}",
             headers: admin.create_new_auth_token
    end.to change(Custom::Concierge::Document, :count).by(-1)
    expect(response).to have_http_status(:success)
  end

  it 'forbids a non-admin agent from destroying a document' do
    document = create(:custom_concierge_document, account: account, assistant: assistant)
    expect do
      delete "/api/v1/accounts/#{account.id}/captain/documents/#{document.id}",
             headers: agent.create_new_auth_token
    end.not_to change(Custom::Concierge::Document, :count)
    expect(response).to have_http_status(:unauthorized)
  end

  it 'enqueues ingestion on sync' do
    document = create(:custom_concierge_document, account: account, assistant: assistant)
    expect(Custom::Concierge::DocumentIngestionJob).to receive(:perform_later).with(document.id)
    post "/api/v1/accounts/#{account.id}/captain/documents/#{document.id}/sync",
         headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
  end

  it 'forbids a non-admin agent from syncing a document' do
    document = create(:custom_concierge_document, account: account, assistant: assistant)
    expect(Custom::Concierge::DocumentIngestionJob).not_to receive(:perform_later)
    post "/api/v1/accounts/#{account.id}/captain/documents/#{document.id}/sync",
         headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
  end
end

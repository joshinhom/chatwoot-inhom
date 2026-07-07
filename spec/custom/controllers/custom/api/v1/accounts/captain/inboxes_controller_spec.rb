require 'rails_helper'

RSpec.describe 'Captain Inboxes API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:assistant) { create(:custom_concierge_assistant, account: account) }
  let(:inbox) { create(:inbox, account: account) }

  it 'links and lists inboxes' do
    post "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/inboxes",
         params: { inbox: { inbox_id: inbox.id } }, headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)

    get "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/inboxes",
        headers: admin.create_new_auth_token
    expect(response.parsed_body.to_json).to include(inbox.name)
    expect(response.parsed_body['payload']).to be_present
  end

  it 'unlinks an inbox' do
    Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox)
    delete "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/inboxes/#{inbox.id}",
           headers: admin.create_new_auth_token
    expect(response).to have_http_status(:success)
    expect(assistant.reload.inboxes).to be_empty
  end

  it 'allows a non-admin agent to list inboxes' do
    Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox)
    get "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/inboxes",
        headers: agent.create_new_auth_token
    expect(response).to have_http_status(:success)
  end

  it 'forbids a non-admin agent from linking an inbox' do
    expect do
      post "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/inboxes",
           params: { inbox: { inbox_id: inbox.id } }, headers: agent.create_new_auth_token
    end.not_to change(Custom::Concierge::AssistantInbox, :count)
    expect(response).to have_http_status(:unauthorized)
  end

  it 'forbids a non-admin agent from unlinking an inbox' do
    Custom::Concierge::AssistantInbox.create!(assistant: assistant, inbox: inbox)
    delete "/api/v1/accounts/#{account.id}/captain/assistants/#{assistant.id}/inboxes/#{inbox.id}",
           headers: agent.create_new_auth_token
    expect(response).to have_http_status(:unauthorized)
    expect(assistant.reload.inboxes).to include(inbox)
  end
end

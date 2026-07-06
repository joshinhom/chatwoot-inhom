require 'rails_helper'

RSpec.describe Custom::Concierge::Response, type: :model do
  it 'defaults to pending' do
    expect(create(:custom_concierge_response).status).to eq('pending')
  end

  it 'exposes an approved scope' do
    approved = create(:custom_concierge_response, status: :approved)
    create(:custom_concierge_response, status: :pending)
    expect(described_class.approved).to eq([approved])
  end
end

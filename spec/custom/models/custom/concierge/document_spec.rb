require 'rails_helper'

RSpec.describe Custom::Concierge::Document, type: :model do
  it { is_expected.to validate_presence_of(:external_link) }

  it 'defaults to in_progress' do
    expect(create(:custom_concierge_document).status).to eq('in_progress')
  end
end

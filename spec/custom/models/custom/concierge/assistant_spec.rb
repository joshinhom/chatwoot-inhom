require 'rails_helper'

RSpec.describe Custom::Concierge::Assistant, type: :model do
  it { is_expected.to validate_presence_of(:name) }

  it 'belongs to an account' do
    assistant = create(:custom_concierge_assistant)
    expect(assistant.account).to be_present
  end

  it 'stores config as a hash' do
    assistant = create(:custom_concierge_assistant, config: { 'product_name' => 'X' })
    expect(assistant.reload.config['product_name']).to eq('X')
  end
end

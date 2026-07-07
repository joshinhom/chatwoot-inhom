FactoryBot.define do
  factory :custom_concierge_response, class: 'Custom::Concierge::Response' do
    account
    assistant { association :custom_concierge_assistant, account: account }
    question { 'How much?' }
    answer { 'It depends.' }
  end
end

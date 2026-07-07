FactoryBot.define do
  factory :custom_concierge_document, class: 'Custom::Concierge::Document' do
    account
    assistant { association :custom_concierge_assistant, account: account }
    sequence(:external_link) { |n| "https://example.com/doc-#{n}" }
    name { 'Doc' }
  end
end

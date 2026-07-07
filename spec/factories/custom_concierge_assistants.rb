FactoryBot.define do
  factory :custom_concierge_assistant, class: 'Custom::Concierge::Assistant' do
    account
    sequence(:name) { |n| "Assistant #{n}" }
    config { {} }
  end
end

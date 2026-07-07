class Custom::Concierge::FaqLearningJob < ApplicationJob
  queue_as :low

  def perform(conversation_id)
    conversation = Conversation.find(conversation_id)
    assistant = conversation.inbox.concierge_assistant
    return if assistant.blank?

    transcript = conversation.messages.where(private: false)
                             .where(message_type: [:incoming, :outgoing])
                             .order(:created_at).map(&:content).join("\n")
    return if transcript.blank?

    faqs = Custom::Concierge::FaqExtractorService.new(transcript, Custom::Concierge::LlmClient.new).call
    faqs.each do |faq|
      assistant.responses.create!(
        account_id: assistant.account_id, question: faq[:question],
        answer: faq[:answer], status: :pending,
        documentable: conversation
      )
    end
  rescue Custom::Concierge::LlmClient::NotConfiguredError
    raise
  rescue StandardError => e
    Rails.logger.error("[Concierge] faq learning failed for #{conversation_id}: #{e.message}")
  end
end

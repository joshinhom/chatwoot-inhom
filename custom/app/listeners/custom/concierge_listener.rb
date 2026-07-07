class Custom::ConciergeListener < BaseListener
  def conversation_resolved(event)
    conversation = extract_conversation_and_account(event)[0]
    return unless conversation.inbox.concierge_assistant

    Custom::Concierge::FaqLearningJob.perform_later(conversation.id)
  end
end

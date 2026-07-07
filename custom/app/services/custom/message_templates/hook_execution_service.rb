module Custom::MessageTemplates::HookExecutionService
  private

  def trigger_templates
    super
    trigger_concierge_response
  end

  def trigger_concierge_response
    return unless message.incoming?
    return unless conversation.pending?

    assistant = conversation.inbox.concierge_assistant
    return if assistant.blank?

    Custom::Concierge::ResponseJob.perform_later(message.id)
  end
end

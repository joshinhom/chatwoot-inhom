class Custom::Concierge::ResponseJob < ApplicationJob
  queue_as :high

  def perform(message_id)
    message = Message.find(message_id)
    conversation = message.conversation
    assistant = conversation.inbox.concierge_assistant
    return if assistant.blank?

    session = Custom::Concierge::ConversationSession.find_or_create_by!(conversation: conversation) do |s|
      s.account_id = conversation.account_id
      s.assistant = assistant
    end

    result = Custom::Concierge::ResponseBuilderService.new(
      assistant: assistant, history: history_for(conversation)
    ).generate

    post_reply(conversation, result[:reply]) if result[:reply].present?

    if result[:handoff]
      handoff!(conversation, result[:handoff_summary])
      session.handed_off!
    else
      session.active!
    end
  rescue Custom::Concierge::LlmClient::NotConfiguredError => e
    Rails.logger.error("[Concierge] response job misconfigured: #{e.message}")
    handoff!(conversation, nil, failure: true) if conversation
    session&.failed!
  rescue StandardError => e
    Rails.logger.error("[Concierge] response job failed: #{e.message}")
    handoff!(conversation, nil, failure: true) if conversation
    session&.failed!
  end

  private

  def history_for(conversation)
    conversation.messages.where(private: false)
                .where(message_type: [:incoming, :outgoing])
                .order(:created_at)
                .map { |m| { role: m.incoming? ? :user : :assistant, content: m.content.to_s } }
  end

  def post_reply(conversation, content)
    conversation.messages.create!(
      account_id: conversation.account_id, inbox_id: conversation.inbox_id,
      message_type: :outgoing, content: content
    )
  end

  def handoff!(conversation, summary, failure: false)
    note = failure ? I18n.t('concierge.handoff.failure_note') : summary
    if note.present?
      conversation.messages.create!(
        account_id: conversation.account_id, inbox_id: conversation.inbox_id,
        message_type: :outgoing, private: true, content: note
      )
    end
    post_reply(conversation, I18n.t('concierge.handoff.customer_message')) if failure
    conversation.bot_handoff!
  end
end

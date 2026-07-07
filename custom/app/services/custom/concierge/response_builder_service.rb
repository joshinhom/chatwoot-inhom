class Custom::Concierge::ResponseBuilderService
  class ReplySchema < RubyLLM::Schema
    string :reply, description: 'The message to send to the user'
    boolean :handoff, description: 'Whether this conversation should be handed off to a human'
    string :handoff_summary, description: 'One or two sentence summary of the customer need, for the human agent'
  end

  def initialize(assistant:, history:, llm: Custom::Concierge::LlmClient.new)
    @assistant = assistant
    @history = history
    @llm = llm
  end

  def generate
    matches = Custom::Concierge::RetrievalService.new(@assistant, @llm)
                                                 .top_matches(last_user_message)
    raw = @llm.chat(system: system_prompt(matches), messages: @history, schema: ReplySchema)
    {
      reply: raw['reply'] || raw[:reply],
      handoff: raw['handoff'] || raw[:handoff] || false,
      handoff_summary: raw['handoff_summary'] || raw[:handoff_summary]
    }
  end

  private

  def last_user_message
    @history.reverse.find { |m| m[:role].to_s == 'user' }&.dig(:content).to_s
  end

  def config
    @assistant.config || {}
  end

  def system_prompt(matches)
    knowledge = matches.map { |m| "Q: #{m.question}\nA: #{m.answer}" }.join("\n\n")
    <<~PROMPT
      你是「#{config['product_name'] || @assistant.name}」的客服助理。
      #{config['instructions']}
      只根據以下已知資訊回答，不得杜撰；資訊不足或客戶表達明確購買/洽談意願時，
      將 handoff 設為 true，並在 handoff_summary 用一到兩句話摘要客戶需求。
      #{config['handoff_message'].present? ? "轉接時的招呼語參考：#{config['handoff_message']}" : ''}

      已知資訊：
      #{knowledge.presence || '（目前沒有相關資料）'}
    PROMPT
  end
end

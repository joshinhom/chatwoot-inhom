class Custom::Concierge::FaqExtractorService
  class FaqSchema < RubyLLM::Schema
    array :faqs do
      object do
        string :question
        string :answer
      end
    end
  end

  def initialize(content, llm_client)
    @content = content
    @llm = llm_client
  end

  def call
    result = @llm.chat(
      system: '你是知識庫整理助手。將提供的內容拆解成精簡的問答對，只根據內容本身，不得杜撰。',
      messages: [{ role: :user, content: @content }],
      schema: FaqSchema
    )
    (result['faqs'] || result[:faqs]).map { |f| { question: f['question'] || f[:question], answer: f['answer'] || f[:answer] } }
  end
end

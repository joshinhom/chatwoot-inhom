class Custom::Concierge::LlmClient
  class NotConfiguredError < StandardError; end

  EMBEDDING_MODEL = 'text-embedding-3-small'.freeze
  CHAT_MODEL = 'gpt-4.1-mini'.freeze

  # NOTE: `api_key:` only gates the NotConfiguredError presence check. The actual
  # OpenAI calls use whatever `Llm::Config.initialize!` set process-globally from
  # InstallationConfig — it is NOT routed per instance. Do not pass a per-tenant
  # key here expecting per-call routing; that would require `Llm::Config.with_api_key`
  # and is intentionally out of scope for phase 1 (single system key).
  def initialize(api_key: nil)
    @api_key = api_key || InstallationConfig.find_by(name: 'CAPTAIN_OPEN_AI_API_KEY')&.value
    raise NotConfiguredError, 'OpenAI API key not configured' if @api_key.blank?

    Llm::Config.initialize!
  end

  def embed(text)
    RubyLLM.embed(text, model: EMBEDDING_MODEL).vectors
  end

  # schema: a RubyLLM::Schema subclass
  def chat(system:, messages:, schema:)
    conversation = RubyLLM.chat(model: CHAT_MODEL)
    conversation.with_instructions(system)
    conversation.with_schema(schema)
    messages.each { |m| conversation.add_message(role: m[:role], content: m[:content]) }
    conversation.complete.content
  end
end

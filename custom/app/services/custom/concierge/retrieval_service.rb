class Custom::Concierge::RetrievalService
  def initialize(assistant, llm = Custom::Concierge::LlmClient.new)
    @assistant = assistant
    @llm = llm
  end

  def top_matches(query, limit: 5)
    vector = @llm.embed(query)
    @assistant.responses.approved
              .nearest_neighbors(:embedding, vector, distance: 'cosine')
              .first(limit)
  end
end

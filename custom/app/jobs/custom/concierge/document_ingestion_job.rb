class Custom::Concierge::DocumentIngestionJob < ApplicationJob
  queue_as :low

  def perform(document_id)
    document = Custom::Concierge::Document.find(document_id)
    document.update!(status: :in_progress)
    document.responses.destroy_all

    llm = Custom::Concierge::LlmClient.new
    # URL documents are fetched; pasted-text documents already carry their content.
    content = document.external_link.present? ? Custom::Concierge::PageFetcherService.new(document.external_link).call : document.content
    faqs = Custom::Concierge::FaqExtractorService.new(content, llm).call

    faqs.each do |faq|
      document.responses.create!(
        account_id: document.account_id,
        assistant: document.assistant,
        question: faq[:question],
        answer: faq[:answer],
        status: :approved,
        embedding: llm.embed(faq[:question])
      )
    end

    document.update!(content: content, status: :available)
  rescue Custom::Concierge::LlmClient::NotConfiguredError
    raise # misconfiguration is a setup bug — fail loud, don't mask as a per-document failure
  rescue StandardError => e
    Rails.logger.error("[Concierge] ingestion failed for #{document_id}: #{e.message}")
    document&.update(status: :failed)
  end
end

class Custom::Api::V1::Accounts::Captain::DocumentsController < Custom::Api::V1::Accounts::Captain::BaseController
  before_action -> { check_authorization(Custom::Concierge::Document) }
  before_action :set_document, only: [:show, :destroy, :sync]

  def index
    @documents = Custom::Concierge::Document.where(account_id: Current.account.id).includes(:assistant)
    @documents = @documents.where(assistant_id: params[:assistant_id]) if params[:assistant_id].present?
    @documents = @documents.where('name ILIKE ?', "%#{params[:search_key]}%") if params[:search_key].present?
    @documents = @documents.order(created_at: :desc).page(params[:page])
  end

  def show; end

  def create
    assistant = Current.account.custom_concierge_assistants.find(params[:assistant_id])
    @document = Custom::Concierge::Document.create!(
      account_id: Current.account.id, assistant: assistant,
      external_link: document_params[:external_link], name: document_params[:name]
    )
    Custom::Concierge::DocumentIngestionJob.perform_later(@document.id)
    render :show
  end

  def sync
    Custom::Concierge::DocumentIngestionJob.perform_later(@document.id)
    render :show
  end

  def destroy
    @document.destroy!
    head :ok
  end

  private

  def set_document
    @document = Custom::Concierge::Document.where(account_id: Current.account.id).find(params[:id])
  end

  def document_params
    params.require(:document).permit(:external_link, :name)
  end
end

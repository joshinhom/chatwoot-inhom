class Custom::Api::V1::Accounts::Captain::AssistantResponsesController < Custom::Api::V1::Accounts::Captain::BaseController
  before_action -> { check_authorization(Custom::Concierge::Response) }
  before_action :set_response, only: [:show, :update, :destroy]

  def index
    @responses = Custom::Concierge::Response.where(account_id: Current.account.id)
    @responses = @responses.where(assistant_id: params[:assistant_id]) if params[:assistant_id].present?
    @responses = @responses.where(status: params[:status]) if params[:status].present?
    if params[:document_id].present?
      @responses = @responses.where(documentable_type: 'Custom::Concierge::Document', documentable_id: params[:document_id])
    end
    @responses = @responses.where('question ILIKE :q OR answer ILIKE :q', q: "%#{params[:search]}%") if params[:search].present?
    @responses = @responses.order(created_at: :desc).page(params[:page])
  end

  def show; end

  def update
    # Capture the transition BEFORE assign_attributes mutates @response.status in memory,
    # otherwise approving? would see the already-assigned 'approved' status and skip embedding.
    embed_on_approval = approving?
    @response.assign_attributes(response_params)
    @response.embedding = Custom::Concierge::LlmClient.new.embed(@response.question) if embed_on_approval
    @response.save!
    render :show
  end

  def destroy
    @response.destroy!
    head :ok
  end

  private

  def approving?
    response_params[:status] == 'approved' && !@response.approved?
  end

  def set_response
    @response = Custom::Concierge::Response.where(account_id: Current.account.id).find(params[:id])
  end

  def response_params
    params.require(:assistant_response).permit(:question, :answer, :status)
  end
end

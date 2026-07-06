class Custom::Api::V1::Accounts::Captain::AssistantsController < Custom::Api::V1::Accounts::Captain::BaseController
  before_action :set_assistant, only: [:show, :update, :destroy]

  def index
    @assistants = Current.account.custom_concierge_assistants
                         .order(created_at: :desc)
                         .page(params[:page])
    @assistants = @assistants.where('name ILIKE ?', "%#{params[:searchKey]}%") if params[:searchKey].present?
  end

  def show; end

  def create
    @assistant = Current.account.custom_concierge_assistants.create!(assistant_params)
    render :show
  end

  def update
    @assistant.update!(assistant_params)
    render :show
  end

  def destroy
    @assistant.destroy!
    head :ok
  end

  private

  def set_assistant
    @assistant = Current.account.custom_concierge_assistants.find(params[:id])
  end

  def assistant_params
    params.require(:assistant).permit(:name, :description, config: {})
  end
end

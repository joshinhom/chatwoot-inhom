class Custom::Api::V1::Accounts::Captain::InboxesController < Custom::Api::V1::Accounts::Captain::BaseController
  before_action -> { check_authorization(Custom::Concierge::Assistant) }
  before_action :set_assistant

  def index
    @inboxes = @assistant.inboxes.page(params[:page])
  end

  def create
    inbox = Current.account.inboxes.find(params.require(:inbox).require(:inbox_id))
    Custom::Concierge::AssistantInbox.create!(assistant: @assistant, inbox: inbox)
    @inboxes = @assistant.reload.inboxes.page(params[:page])
    render :index
  end

  def destroy
    @assistant.assistant_inboxes.where(inbox_id: params[:id]).destroy_all
    head :ok
  end

  private

  def set_assistant
    @assistant = Current.account.custom_concierge_assistants.find(params[:assistant_id])
  end
end

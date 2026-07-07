class Custom::Concierge::ResponsePolicy < ApplicationPolicy
  def index?
    true
  end

  def show?
    true
  end

  def update?
    @account_user.administrator?
  end

  def destroy?
    @account_user.administrator?
  end
end

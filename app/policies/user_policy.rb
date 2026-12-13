class UserPolicy < ApplicationPolicy
  def index? = manages_staff?
  def show? = manages_staff?
  def create? = manages_staff?
  def update? = manages_staff?
  def reset_password? = manages_staff?

  private
    def manages_staff? = user.can?("users.manage")
end

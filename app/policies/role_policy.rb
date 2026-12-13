class RolePolicy < ApplicationPolicy
  def index? = user.can?("users.manage") || user.can?("roles.manage")
end

class SearchPolicy < ApplicationPolicy
  def show? = true
  def full_kyc? = user.can?("members.view_kyc")
end

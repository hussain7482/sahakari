class DashboardPolicy < ApplicationPolicy
  def show? = true
  def view_money? = %w[ledgers.manage daybook.view reports.view].any? { |permission| user.can?(permission) }
  def view_entries? = user.can?("daybook.view")
end

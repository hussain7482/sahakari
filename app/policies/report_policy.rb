class ReportPolicy < ApplicationPolicy
  def show? = user.can?("reports.view")
end

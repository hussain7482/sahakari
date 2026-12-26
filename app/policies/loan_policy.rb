class LoanPolicy < ApplicationPolicy
  def index? = true
  def show? = true
  def quote? = true
  def create? = user.can?("loans.give")
  def repay? = user.can?("loans.repay")

  def permitted_attributes = %i[loan_type principal annual_rate period_months start_date]
end

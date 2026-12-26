class FixedDepositPolicy < ApplicationPolicy
  def index? = true
  def show? = true
  def quote? = true
  def create? = user.can?("deposits.open")
  def pay_out? = user.can?("deposits.pay_out")
  def close_early? = user.can?("deposits.close_early")

  def permitted_attributes = %i[amount annual_rate period_months start_date]
end

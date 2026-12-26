class TermDepositPolicy < ApplicationPolicy
  def index? = true
  def show? = true
  def quote? = true
  def create? = user.can?("deposits.open")
  def pay_out? = user.can?("deposits.pay_out")
  def close_early? = user.can?("deposits.close_early")
end

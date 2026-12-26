class VoucherPolicy < ApplicationPolicy
  def index? = user.can?("daybook.view")
  def show? = user.can?("daybook.view")
  def create? = user.can?("vouchers.post_manual")
  def reverse? = user.can?("vouchers.reverse")
end

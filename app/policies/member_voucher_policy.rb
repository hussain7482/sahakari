class MemberVoucherPolicy < ApplicationPolicy
  def index? = true
  def show? = true
  def create? = user.can?("vouchers.post_manual")
  def update? = create? && (record.pending? || user.can?("vouchers.reverse"))
  def destroy? = create?
  def pay? = create?

  def permitted_attributes
    [ :voucher_type, :voucher_date, :account_number, :amount, :cheque_number, :narration, { notes: {} } ]
  end
end

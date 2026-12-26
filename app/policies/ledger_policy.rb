class LedgerPolicy < ApplicationPolicy
  EDITABLE_ATTRIBUTES = %i[name note opening_balance].freeze
  CREATION_ATTRIBUTES = (EDITABLE_ATTRIBUTES + %i[ledger_type subtype]).freeze

  def index? = true
  def show? = true
  def create? = manages_ledgers?
  def update? = manages_ledgers?
  def destroy? = manages_ledgers?
  def statement? = user.can?("daybook.view")
  def view_balances? = manages_ledgers? || user.can?("daybook.view") || user.can?("reports.view")

  def permitted_attributes_for_create = CREATION_ATTRIBUTES
  def permitted_attributes_for_update = EDITABLE_ATTRIBUTES

  private
    def manages_ledgers? = user.can?("ledgers.manage")
end

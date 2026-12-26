class RecurringDepositsController < AuthenticatedController
  include MoneyLedgerParam
  include TermDepositResponses

  def index
    authorize RecurringDeposit
    deposits = policy_scope(RecurringDeposit)
    deposits = deposits.where(member_id: params[:member_id]) if params[:member_id].present?
    deposits = deposits.search(params[:q]) if params[:q].present?
    summary = deposits.summary
    deposits = deposits.in_state(params[:state]) if params[:state].present?
    deposits = params[:sort] == "dues" ? deposits.by_next_due : deposits.order(id: :desc)
    render_paginated(deposits.includes(:member), **summary) { |deposit| recurring_deposit_json(deposit) }
  end

  def show
    deposit = authorize policy_scope(RecurringDeposit).find(params[:id])
    render json: recurring_deposit_json(deposit).merge(schedule: deposit.schedule)
  end

  def create
    deposit = authorize Current.society.recurring_deposits.new
    details = params.require(:recurring_deposit)
    deposit.assign_attributes(permitted_attributes(deposit))
    deposit.member = policy_scope(Member).find(details.require(:member_id))
    deposit.open!(created_by: Current.user, first_installment_ledger: first_installment_ledger(deposit, details))
    render json: recurring_deposit_json(deposit), status: :created
  end

  private
    def first_installment_ledger(deposit, details)
      return unless ActiveModel::Type::Boolean.new.cast(details[:collect_first])

      authorize deposit, :collect?
      money_ledger(details[:pay_ledger_id])
    end
end

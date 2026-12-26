class FixedDepositsController < AuthenticatedController
  include FixedDepositResponses
  include MoneyLedgerParam

  def index
    authorize FixedDeposit
    deposits = policy_scope(FixedDeposit)
    deposits = deposits.where(member_id: params[:member_id]) if params[:member_id].present?
    deposits = deposits.search(params[:q]) if params[:q].present?
    summary = deposits.summary
    deposits = deposits.in_state(params[:state]) if params[:state].present?
    render_paginated(deposits.includes(:member).order(id: :desc), **summary) { |deposit| fixed_deposit_json(deposit) }
  end

  def show
    render json: fixed_deposit_json(authorize(policy_scope(FixedDeposit).find(params[:id])))
  end

  def create
    deposit = authorize Current.society.fixed_deposits.new
    details = params.require(:fixed_deposit)
    deposit.assign_attributes(permitted_attributes(deposit))
    deposit.member = policy_scope(Member).find(details.require(:member_id))
    deposit.open!(pay_ledger: money_ledger(details[:pay_ledger_id]), created_by: Current.user)
    render json: fixed_deposit_json(deposit), status: :created
  end
end

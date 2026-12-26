class LoansController < AuthenticatedController
  include LoanResponses
  include MoneyLedgerParam

  def index
    authorize Loan
    loans = policy_scope(Loan)
    loans = loans.where(member_id: params[:member_id]) if params[:member_id].present?
    loans = loans.where(loan_type: params[:loan_type]) if params[:loan_type].present?
    loans = loans.search(params[:q]) if params[:q].present?
    summary = loans.summary
    loans = loans.in_state(params[:state]) if params[:state].present?
    render_paginated(loans.includes(:member, :fixed_deposit).order(id: :desc), **summary) { |loan| loan_json(loan) }
  end

  def show
    loan = authorize policy_scope(Loan).find(params[:id])
    render json: loan_json(loan).merge(
      schedule: EmiPlan.new(loan).installments,
      repayments: loan.repayments.as_json(only: %i[id voucher_id paid_on amount interest principal])
    )
  end

  def create
    loan = authorize Current.society.loans.new
    details = params.require(:loan)
    loan.assign_attributes(permitted_attributes(loan))
    loan.member = policy_scope(Member).find(details.require(:member_id))
    loan.fixed_deposit = policy_scope(FixedDeposit).find(details[:fixed_deposit_id]) if details[:fixed_deposit_id].present?
    loan.give!(pay_ledger: money_ledger(details[:pay_ledger_id]), created_by: Current.user)
    render json: loan_json(loan), status: :created
  end
end

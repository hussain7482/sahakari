module Loans
  class RepaymentsController < AuthenticatedController
    include DateParams
    include LoanResponses
    include MoneyLedgerParam

    def create
      loan = authorize policy_scope(Loan).find(params[:loan_id]), :repay?
      loan.repay!(amount: Voucher.parse_amount(params[:amount]), on: date_param(:date) || Date.current,
                  pay_ledger: money_ledger(params[:pay_ledger_id]), created_by: Current.user)
      render json: loan_json(loan), status: :created
    end
  end
end

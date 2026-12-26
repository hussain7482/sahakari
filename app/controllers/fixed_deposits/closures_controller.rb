module FixedDeposits
  class ClosuresController < AuthenticatedController
    include DateParams
    include FixedDepositResponses
    include MoneyLedgerParam

    def create
      deposit = policy_scope(FixedDeposit).find(params[:fixed_deposit_id])
      closing_date = date_param(:date) || Date.current
      authorize deposit, closing_date < deposit.maturity_date ? :close_early? : :pay_out?
      deposit.close!(on: closing_date, pay_ledger: money_ledger(params[:pay_ledger_id]), created_by: Current.user)
      render json: fixed_deposit_json(deposit), status: :created
    end
  end
end

module RecurringDeposits
  class CollectionsController < AuthenticatedController
    include DateParams
    include MoneyLedgerParam
    include TermDepositResponses

    def create
      deposit = authorize policy_scope(RecurringDeposit).find(params[:recurring_deposit_id]), :collect?
      deposit.collect!(
        count: Integer(params.fetch(:count, 1).to_s, 10, exception: false) || 0,
        on: date_param(:date) || Date.current,
        pay_ledger: money_ledger(params[:pay_ledger_id]), created_by: Current.user
      )
      render json: recurring_deposit_json(deposit), status: :created
    end
  end
end

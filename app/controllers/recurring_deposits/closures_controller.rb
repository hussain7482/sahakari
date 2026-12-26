module RecurringDeposits
  class ClosuresController < AuthenticatedController
    include TermDepositClosing
    include TermDepositResponses

    def create
      deposit = policy_scope(RecurringDeposit).find(params[:recurring_deposit_id])
      close_deposit!(deposit)
      render json: recurring_deposit_json(deposit), status: :created
    end
  end
end

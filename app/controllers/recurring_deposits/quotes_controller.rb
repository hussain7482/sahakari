module RecurringDeposits
  class QuotesController < AuthenticatedController
    include TermDepositClosing

    def show
      render json: quote_json(authorize(policy_scope(RecurringDeposit).find(params[:recurring_deposit_id]), :quote?))
    end
  end
end

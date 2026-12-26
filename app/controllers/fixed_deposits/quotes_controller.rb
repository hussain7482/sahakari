module FixedDeposits
  class QuotesController < AuthenticatedController
    include TermDepositClosing

    def show
      render json: quote_json(authorize(policy_scope(FixedDeposit).find(params[:fixed_deposit_id]), :quote?))
    end
  end
end

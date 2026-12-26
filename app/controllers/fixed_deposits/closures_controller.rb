module FixedDeposits
  class ClosuresController < AuthenticatedController
    include TermDepositClosing
    include TermDepositResponses

    def create
      deposit = policy_scope(FixedDeposit).find(params[:fixed_deposit_id])
      close_deposit!(deposit)
      render json: fixed_deposit_json(deposit), status: :created
    end
  end
end

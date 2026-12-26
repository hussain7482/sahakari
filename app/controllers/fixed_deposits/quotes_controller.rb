module FixedDeposits
  class QuotesController < AuthenticatedController
    include DateParams

    def show
      deposit = authorize policy_scope(FixedDeposit).find(params[:fixed_deposit_id]), :quote?
      closing_date = date_param(:on) || Date.current
      deposit.ensure_closable!(closing_date)
      quote = deposit.quote(closing_date)
      render json: { on: closing_date, **quote.to_h, total: quote.total }
    end
  end
end

module Loans
  class QuotesController < AuthenticatedController
    include DateParams

    def show
      loan = authorize policy_scope(Loan).find(params[:loan_id]), :quote?
      date = date_param(:on) || Date.current
      loan.ensure_repayable!(date)
      quote = loan.quote(date)
      render json: { on: date, **quote.to_h, payoff: quote.payoff }
    end
  end
end

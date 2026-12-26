module LoanResponses
  LOAN_FIELDS = %i[
    id loan_number loan_type principal annual_rate period_months emi start_date end_date
    outstanding total_repaid interest_paid_until closed_on
  ].freeze

  private
    def loan_json(loan)
      loan.as_json(only: LOAN_FIELDS).merge(
        state: loan.state,
        **amounts_due_today(loan),
        member: loan.member.as_json(only: %i[id member_number full_name phone]),
        fixed_deposit: loan.fixed_deposit&.as_json(only: %i[id deposit_number])
      )
    end

    def amounts_due_today(loan)
      return { interest_due: 0.to_d, payoff: 0.to_d } if loan.closed_on

      quote = loan.quote(Date.current)
      { interest_due: quote.interest_due, payoff: quote.payoff }
    end
end

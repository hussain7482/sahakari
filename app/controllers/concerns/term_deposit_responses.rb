module TermDepositResponses
  TERM_FIELDS = %i[
    id deposit_number annual_rate early_closure_rate_cut period_months start_date maturity_date maturity_amount
    closed_on closed_early paid_interest paid_amount
  ].freeze

  private
    def fixed_deposit_json(deposit)
      term_deposit_json(deposit).merge(amount: deposit.amount)
    end

    def recurring_deposit_json(deposit)
      term_deposit_json(deposit).merge(
        monthly_amount: deposit.monthly_amount, paid_count: deposit.paid_count,
        due_count: deposit.due_count, late_count: deposit.late_count,
        next_number: deposit.next_number, next_due_date: deposit.next_due_date
      )
    end

    def term_deposit_json(deposit)
      deposit.as_json(only: TERM_FIELDS).merge(
        state: deposit.state,
        member: deposit.member.as_json(only: %i[id member_number full_name phone])
      )
    end
end

module FixedDepositResponses
  FIXED_DEPOSIT_FIELDS = %i[
    id deposit_number amount annual_rate early_closure_rate_cut period_months start_date maturity_date maturity_amount
    closed_on closed_early paid_interest paid_amount
  ].freeze

  private
    def fixed_deposit_json(deposit)
      deposit.as_json(only: FIXED_DEPOSIT_FIELDS).merge(
        state: deposit.state,
        member: deposit.member.as_json(only: %i[id member_number full_name phone])
      )
    end
end

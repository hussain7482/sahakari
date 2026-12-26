class FixedDepositPolicy < TermDepositPolicy
  def permitted_attributes = %i[amount annual_rate period_months start_date]
end

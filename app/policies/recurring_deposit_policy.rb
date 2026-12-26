class RecurringDepositPolicy < TermDepositPolicy
  def collect? = user.can?("rd.collect")

  def permitted_attributes = %i[monthly_amount annual_rate period_months start_date]
end

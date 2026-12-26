class RecurringDepositInstallment < ApplicationRecord
  include SocietyOwned

  belongs_to :recurring_deposit, inverse_of: :installments
  belongs_to :voucher

  delegate :monthly_amount, :maturity_date, :period_months, to: :recurring_deposit

  def value_on(closing_date, annual_rate)
    return QuarterlyInterest.after_months(monthly_amount, annual_rate, full_term_months) if full_term?(closing_date)

    days = [ (closing_date - earning_from).to_i, 0 ].max
    [ QuarterlyInterest.after_days(monthly_amount, annual_rate, days),
      QuarterlyInterest.after_months(monthly_amount, annual_rate, full_term_months) ].min
  end

  private
    def due_date = recurring_deposit.due_date(number)

    def earning_from = [ due_date, paid_on ].max

    def full_term_months = period_months - number + 1

    def full_term?(closing_date) = closing_date == maturity_date && paid_on <= due_date
end

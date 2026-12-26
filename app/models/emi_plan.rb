class EmiPlan
  MONTHS_PER_YEAR = 12

  def self.monthly_installment(principal, annual_rate, months)
    monthly_rate = annual_rate.to_f / 100 / MONTHS_PER_YEAR
    return (principal / months).round(2) if monthly_rate.zero?

    growth = (1 + monthly_rate)**months
    (principal.to_f * monthly_rate * growth / (growth - 1)).to_d.round(2)
  end

  def initialize(loan)
    @loan = loan
  end

  def installments
    balance = @loan.principal
    (1..@loan.period_months).map do |number|
      interest = (balance * @loan.annual_rate / 100 / MONTHS_PER_YEAR).round(2)
      payment = number == @loan.period_months ? balance + interest : [ @loan.emi, balance + interest ].min
      balance -= payment - interest
      { number: number, due_date: @loan.start_date >> number, emi: payment, interest: interest, balance: balance }
    end
  end
end

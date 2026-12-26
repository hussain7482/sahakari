module QuarterlyInterest
  QUARTERS_PER_YEAR = 4
  MONTHS_PER_YEAR = 12
  DAYS_PER_YEAR = 365

  def self.after_months(principal, annual_rate, months)
    grow(principal, annual_rate, months.fdiv(MONTHS_PER_YEAR))
  end

  def self.after_days(principal, annual_rate, days)
    grow(principal, annual_rate, days.fdiv(DAYS_PER_YEAR))
  end

  def self.grow(principal, annual_rate, years)
    quarterly_rate = annual_rate.to_f / 100 / QUARTERS_PER_YEAR
    (principal.to_f * (1 + quarterly_rate)**(QUARTERS_PER_YEAR * years)).to_d.round(2)
  end
  private_class_method :grow
end

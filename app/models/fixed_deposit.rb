class FixedDeposit < ApplicationRecord
  include TermDeposit

  NUMBER_PREFIX = "FD"
  RATE_TYPE = :fixed
  LEDGER_CODE = Ledger::FIXED_DEPOSITS
  DUE_SOON_PERIOD = 30.days

  has_many :loans, dependent: :restrict_with_error

  validates :amount, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }

  scope :due_soon, -> { running.where(maturity_date: Date.current..DUE_SOON_PERIOD.from_now.to_date) }

  def self.summary
    { counts: state_counts, held: running.sum(:amount),
      due_soon: { count: due_soon.count, amount: due_soon.sum(:maturity_amount) } }
  end

  def open!(pay_ledger:, created_by:)
    transaction do
      use_society_rate_when_blank
      save!
      post_voucher!(created_by, start_date, "#{deposit_number} opened by #{member.full_name}", [
        { ledger: pay_ledger, debit: amount },
        { ledger: deposits_ledger, credit: amount }
      ])
    end
  end

  def quote(on)
    return TermDeposit::Quote.new(amount, maturity_amount - amount, annual_rate, false) if on >= maturity_date

    grown_amount = QuarterlyInterest.after_days(amount, reduced_rate, (on - start_date).to_i).round(2)
    TermDeposit::Quote.new(amount, grown_amount - amount, reduced_rate, true)
  end

  def ensure_closable!(date)
    running_loan = loans.running.first
    errors.add(:base, "Loan #{running_loan.loan_number} against this deposit must be repaid first") if running_loan
    super
  end

  def undo_voucher!(_voucher)
    errors.add(:base, "Close #{deposit_number} instead of reversing its voucher")
    raise_if_errors!
  end

  private
    def expected_maturity_amount
      QuarterlyInterest.after_months(amount, annual_rate, period_months).round(2)
    end
end

class Loan < ApplicationRecord
  include MemberAccount

  NUMBER_PREFIX = "LN"
  MAX_PERIOD_MONTHS = 240
  PRINCIPAL_LIMIT = 1_000_000_000
  DAYS_PER_YEAR = 365
  STATES = %w[active overdue closed running].freeze
  INSTALLMENTS_DUE_SQL = <<~SQL.squish
    LEAST(loans.period_months, months_between.months -
      CASE WHEN (loans.start_date + make_interval(months => months_between.months))::date > :yesterday THEN 1 ELSE 0 END)
  SQL
  MONTHS_BETWEEN_SQL = <<~SQL.squish
    CROSS JOIN LATERAL (SELECT (
      (EXTRACT(YEAR FROM :yesterday::date) - EXTRACT(YEAR FROM loans.start_date)) * 12
      + EXTRACT(MONTH FROM :yesterday::date) - EXTRACT(MONTH FROM loans.start_date)
    )::int AS months) months_between
  SQL

  Quote = Data.define(:outstanding, :interest_due) do
    def payoff = outstanding + interest_due
  end

  enum :loan_type, { personal: "personal", fixed_deposit: "fixed_deposit" }, suffix: :loan, validate: true

  belongs_to :fixed_deposit, optional: true
  has_many :repayments, -> { order(:id) }, class_name: "LoanRepayment", inverse_of: :loan, dependent: :restrict_with_error

  validates :principal, numericality: { greater_than: 0, less_than: PRINCIPAL_LIMIT }
  validates :annual_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :period_months, numericality: { only_integer: true, in: 1..MAX_PERIOD_MONTHS }
  validate :security_is_acceptable, on: :create

  before_create :fix_terms

  scope :running, -> { where(closed_on: nil) }
  scope :closed, -> { where.not(closed_on: nil) }
  scope :overdue, -> { running.where(id: unscoped.behind_plan.select(:id)) }
  scope :active, -> { running.where.not(id: unscoped.behind_plan.select(:id)) }
  scope :in_state, ->(state) { STATES.include?(state) ? public_send(state) : none }
  scope :behind_plan, -> {
    dates = { yesterday: Date.yesterday, personal: "personal" }
    joins(sanitize_sql_array([ MONTHS_BETWEEN_SQL, dates ])).where(closed_on: nil).where(
      "loans.end_date <= :yesterday OR (loans.loan_type = :personal AND loans.total_repaid < loans.emi * #{INSTALLMENTS_DUE_SQL})", dates
    )
  }
  scope :search, ->(query) {
    joins(:member).left_joins(:fixed_deposit).where(
      "loans.loan_number ILIKE :pattern OR members.full_name ILIKE :pattern OR fixed_deposits.deposit_number ILIKE :pattern",
      pattern: "%#{sanitize_sql_like(query.to_s.strip)}%"
    )
  }

  def self.summary
    { counts: { all: count, active: active.count, overdue: overdue.count, closed: closed.count },
      outstanding: running.sum("loans.outstanding") }
  end

  def give!(pay_ledger:, created_by:)
    transaction do
      fixed_deposit&.lock!
      self.annual_rate = usual_rate if annual_rate_before_type_cast.nil?
      save!
      post_voucher!(created_by, start_date, "#{loan_number} given to #{member.full_name}", [
        { ledger: society.built_in_ledger(Ledger::LOANS), debit: principal },
        { ledger: pay_ledger, credit: principal }
      ])
    end
  end

  def repay!(amount:, on:, pay_ledger:, created_by:)
    with_lock do
      ensure_repayable!(on)
      due = quote(on)
      ensure_acceptable_amount!(amount, due)
      interest = [ amount, due.interest_due ].min
      voucher = post_repayment_voucher!(amount, interest, on, pay_ledger, created_by)
      repayments.create!(society: society, voucher: voucher, paid_on: on, amount: amount, interest: interest,
                         principal: amount - interest, unpaid_interest: due.interest_due - interest)
      refresh_balance!
    end
  end

  def undo_voucher!(voucher)
    with_lock do
      latest = repayments.last
      errors.add(:base, "Only the latest repayment of #{loan_number} can be reversed") if latest.nil? || latest.voucher_id != voucher.id
      errors.add(:base, "#{loan_number} cannot be reopened because its deposit is no longer free") if closed_on && !security_free?
      raise_if_errors!
      latest.destroy!
      refresh_balance!
    end
  end

  def quote(on)
    days = (on - interest_paid_until).to_i
    accrued = (outstanding * annual_rate * days / 100 / DAYS_PER_YEAR).round(2)
    Quote.new(outstanding, unpaid_interest + accrued)
  end

  def ensure_repayable!(date)
    errors.add(:base, "This loan is already repaid") if closed_on
    errors.add(:date, "cannot be before #{interest_paid_until.iso8601}") if date < interest_paid_until
    errors.add(:date, "cannot be in the future") if date.future?
    raise_if_errors!
  end

  def state
    return "closed" if closed_on

    behind_plan? ? "overdue" : "active"
  end

  private
    def behind_plan?
      return true if end_date.past?

      personal_loan? && total_repaid < emi * (1..period_months).count { |number| (start_date >> number).past? }
    end

    def usual_rate
      return society.loan_interest_rate unless fixed_deposit_loan? && fixed_deposit

      fixed_deposit.annual_rate + society.fd_loan_rate_premium
    end

    def fix_terms
      self.loan_number = NumberSequence.next_number!(society, NUMBER_PREFIX)
      self.emi = EmiPlan.monthly_installment(principal, annual_rate, period_months)
      self.end_date = start_date >> period_months
      self.outstanding = principal
      self.interest_paid_until = start_date
    end

    def security_is_acceptable
      return errors.add(:fixed_deposit, "is only for loans against a deposit") if personal_loan? && fixed_deposit
      return unless fixed_deposit_loan?
      return errors.add(:fixed_deposit, "must be a running deposit of this member") unless usable_deposit?

      errors.add(:fixed_deposit, "already has a running loan") if fixed_deposit.loans.running.exists?
      limit = (fixed_deposit.amount * society.fd_loan_limit_percent / 100).round(2)
      errors.add(:principal, "cannot be more than #{limit.to_fs(:delimited)} for this deposit") if principal && principal > limit
    end

    def usable_deposit?
      fixed_deposit && fixed_deposit.member_id == member_id && fixed_deposit.state == "active"
    end

    def security_free?
      fixed_deposit.nil? || (fixed_deposit.closed_on.nil? && fixed_deposit.loans.running.none?)
    end

    def ensure_acceptable_amount!(amount, due)
      errors.add(:amount, "must be greater than 0, with at most 2 decimals") unless amount&.positive?
      errors.add(:amount, "is more than the member owes (#{due.payoff.to_fs(:delimited)})") if amount && amount > due.payoff
      raise_if_errors!
    end

    def post_repayment_voucher!(amount, interest, date, pay_ledger, created_by)
      credits = { Ledger::LOAN_INTEREST => interest, Ledger::LOANS => amount - interest }
                  .select { |_code, credit| credit.positive? }
                  .map { |code, credit| { ledger: society.built_in_ledger(code), credit: credit } }
      post_voucher!(created_by, date, "#{loan_number} repayment from #{member.full_name}", [ { ledger: pay_ledger, debit: amount }, *credits ])
    end

    def refresh_balance!
      paid = repayments.reload.to_a
      owed = principal - paid.sum(0.to_d, &:principal)
      unpaid = paid.last&.unpaid_interest || 0.to_d
      paid_until = paid.last&.paid_on || start_date
      update!(outstanding: owed, unpaid_interest: unpaid, interest_paid_until: paid_until,
              total_repaid: paid.sum(0.to_d, &:amount), closed_on: (paid_until if (owed + unpaid).zero?))
    end
end

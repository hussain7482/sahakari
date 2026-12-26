class FixedDeposit < ApplicationRecord
  include SocietyOwned

  NUMBER_PREFIX = "FD"
  MAX_PERIOD_MONTHS = 120
  AMOUNT_LIMIT = 1_000_000_000
  DUE_SOON_PERIOD = 30.days
  STATES = %w[active matured closed].freeze

  Quote = Data.define(:principal, :interest, :annual_rate, :premature) do
    def total = principal + interest
  end

  belongs_to :member
  has_many :vouchers, as: :source, dependent: :restrict_with_error

  validates :amount, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }
  validates :annual_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :period_months, numericality: { only_integer: true, in: 1..MAX_PERIOD_MONTHS }
  validates :start_date, presence: true
  validate :start_date_within_books, on: :create
  validate :member_is_active, on: :create

  before_create :fix_terms

  scope :active, -> { where(closed_on: nil, maturity_date: Date.current.next_day..) }
  scope :matured, -> { where(closed_on: nil, maturity_date: ..Date.current) }
  scope :closed, -> { where.not(closed_on: nil) }
  scope :running, -> { where(closed_on: nil) }
  scope :due_soon, -> { running.where(maturity_date: Date.current..DUE_SOON_PERIOD.from_now.to_date) }
  scope :in_state, ->(state) { STATES.include?(state) ? public_send(state) : none }
  scope :search, ->(query) {
    joins(:member).where("fixed_deposits.deposit_number ILIKE :pattern OR members.full_name ILIKE :pattern",
                         pattern: "%#{sanitize_sql_like(query.to_s.strip)}%")
  }

  def self.summary
    { counts: { all: count, active: active.count, matured: matured.count, closed: closed.count },
      held: running.sum(:amount),
      due_soon: { count: due_soon.count, amount: due_soon.sum(:maturity_amount) } }
  end

  def open!(pay_ledger:, created_by:)
    transaction do
      self.annual_rate = RateSlab.rate_for(society, :fixed, period_months) if annual_rate_before_type_cast.nil?
      save!
      post_voucher!(created_by, start_date, "#{deposit_number} opened by #{member.full_name}", [
        { ledger: pay_ledger, debit: amount },
        { ledger: deposits_ledger, credit: amount }
      ])
    end
  end

  def close!(on:, pay_ledger:, created_by:)
    with_lock do
      ensure_closable!(on)
      payout = quote(on)
      update!(closed_on: on, closed_early: payout.premature, paid_interest: payout.interest, paid_amount: payout.total)
      post_voucher!(created_by, on, "#{deposit_number} closed, paid to #{member.full_name}", payout_entries(payout, pay_ledger))
    end
  end

  def quote(on)
    return Quote.new(amount, maturity_amount - amount, annual_rate, false) if on >= maturity_date

    reduced_rate = [ annual_rate - early_closure_rate_cut, 0.to_d ].max
    grown_amount = QuarterlyInterest.after_days(amount, reduced_rate, (on - start_date).to_i)
    Quote.new(amount, grown_amount - amount, reduced_rate, true)
  end

  def ensure_closable!(date)
    errors.add(:base, "This deposit is already closed") if closed_on
    errors.add(:closed_on, "cannot be before the start date") if date < start_date
    errors.add(:closed_on, "cannot be in the future") if date.future?
    raise ActiveRecord::RecordInvalid, self if errors.any?
  end

  def state
    return "closed" if closed_on

    maturity_date.after?(Date.current) ? "active" : "matured"
  end

  private
    def fix_terms
      self.deposit_number = NumberSequence.next_number!(society, NUMBER_PREFIX)
      self.early_closure_rate_cut = society.early_closure_rate_cut
      self.maturity_date = start_date >> period_months
      self.maturity_amount = QuarterlyInterest.after_months(amount, annual_rate, period_months)
    end

    def post_voucher!(created_by, date, narration, entries)
      Voucher.post!(society: society, created_by: created_by, voucher_date: date, narration: narration, entries: entries, source: self)
    end

    def payout_entries(payout, pay_ledger)
      entries = [ { ledger: deposits_ledger, debit: payout.principal }, { ledger: pay_ledger, credit: payout.total } ]
      entries << { ledger: society.built_in_ledger(Ledger::DEPOSIT_INTEREST), debit: payout.interest } if payout.interest.positive?
      entries
    end

    def deposits_ledger = society.built_in_ledger(Ledger::FIXED_DEPOSITS)

    def start_date_within_books
      problem = start_date && society.books_date_problem(start_date)
      errors.add(:start_date, problem) if problem
    end

    def member_is_active
      errors.add(:member, "is not an active member") unless member&.active?
    end
end

class RecurringDeposit < ApplicationRecord
  include TermDeposit

  NUMBER_PREFIX = "RD"
  RATE_TYPE = :recurring
  LEDGER_CODE = Ledger::RECURRING_DEPOSITS
  NEXT_DUE_DATE_SQL = "(recurring_deposits.start_date + make_interval(months => recurring_deposits.paid_count))::date"
  DUE_COUNT_SQL = <<~SQL.squish
    GREATEST(0, LEAST(recurring_deposits.period_months,
      (EXTRACT(YEAR FROM :month_end::date) - EXTRACT(YEAR FROM recurring_deposits.start_date)) * 12
      + EXTRACT(MONTH FROM :month_end::date) - EXTRACT(MONTH FROM recurring_deposits.start_date) + 1
    ) - recurring_deposits.paid_count)
  SQL

  has_many :installments, -> { order(:number) }, class_name: "RecurringDepositInstallment",
                                                 inverse_of: :recurring_deposit, dependent: :restrict_with_error

  validates :monthly_amount, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }

  scope :by_next_due, -> { order(Arel.sql("paid_count >= period_months, #{NEXT_DUE_DATE_SQL}, recurring_deposits.id")) }

  scope :with_dues, -> {
    active.where(sanitize_sql_array([ "#{DUE_COUNT_SQL} > 0", { month_end: Date.current.end_of_month } ]))
  }

  def self.summary
    { counts: state_counts, saved: saved_amount, to_collect: to_collect }
  end

  def self.saved_amount = running.sum("recurring_deposits.paid_count * recurring_deposits.monthly_amount")

  def self.to_collect
    due_count = sanitize_sql_array([ DUE_COUNT_SQL, { month_end: Date.current.end_of_month } ])
    count, amount = active.pick(Arel.sql("COALESCE(SUM(#{due_count}), 0)"),
                                Arel.sql("COALESCE(SUM(#{due_count} * recurring_deposits.monthly_amount), 0)"))
    { count: count.to_i, amount: amount }
  end

  def open!(created_by:, first_installment_ledger: nil)
    transaction do
      use_society_rate_when_blank
      save!
      collect!(count: 1, on: start_date, pay_ledger: first_installment_ledger, created_by: created_by) if first_installment_ledger
    end
  end

  def collect!(count:, on:, pay_ledger:, created_by:)
    with_lock do
      ensure_collectable!(count, on)
      numbers = (paid_count + 1)..(paid_count + count)
      voucher = post_voucher!(created_by, on, collection_narration(numbers), [
        { ledger: pay_ledger, debit: monthly_amount * count },
        { ledger: deposits_ledger, credit: monthly_amount * count }
      ])
      numbers.each { |number| installments.create!(society: society, voucher: voucher, number: number, paid_on: on) }
      update!(paid_count: numbers.last)
    end
  end

  def undo_voucher!(voucher)
    with_lock do
      collected = installments.where(voucher: voucher).to_a
      errors.add(:base, "#{deposit_number} is closed, so its vouchers cannot be reversed") if closed_on
      errors.add(:base, "Only the latest collection of #{deposit_number} can be reversed") if collected.last&.number != paid_count
      raise_if_errors!
      collected.each(&:destroy!)
      update!(paid_count: paid_count - collected.size)
    end
  end

  def quote(on)
    premature = on < maturity_date
    rate = premature ? reduced_rate : annual_rate
    closing_date = [ on, maturity_date ].min
    principal = monthly_amount * paid_count
    total = installments.sum(0.to_d) { |installment| installment.value_on(closing_date, rate) }.round(2)
    TermDeposit::Quote.new(principal, total - principal, rate, premature)
  end

  def due_date(number) = start_date >> (number - 1)

  def next_number = (paid_count + 1 if state == "active" && paid_count < period_months)

  def next_due_date = next_number && due_date(next_number)

  def due_count = unpaid_count_by(Date.current.end_of_month)

  def late_count = unpaid_count_by(Date.yesterday)

  def schedule
    paid = installments.index_by(&:number)
    (1..period_months).map do |number|
      { number: number, due_date: due_date(number), status: installment_status(number),
        paid_on: paid[number]&.paid_on, voucher_id: paid[number]&.voucher_id }
    end
  end

  private
    def expected_maturity_amount
      (1..period_months).sum(0.to_d) { |months| QuarterlyInterest.after_months(monthly_amount, annual_rate, months) }.round(2)
    end

    def earliest_closing_date = [ start_date, installments.maximum(:paid_on) ].compact.max

    def unpaid_count_by(date)
      return 0 unless state == "active"

      [ (1..period_months).count { |number| due_date(number) <= date } - paid_count, 0 ].max
    end

    def installment_status(number)
      return "paid" if number <= paid_count
      return "skipped" unless state == "active"
      return "late" if due_date(number).past?

      number == paid_count + late_count + 1 ? "due" : "upcoming"
    end

    def collection_narration(numbers)
      label = numbers.one? ? "installment #{numbers.first}" : "installments #{numbers.first} to #{numbers.last}"
      "#{deposit_number} #{label} from #{member.full_name}"
    end

    def ensure_collectable!(count, date)
      errors.add(:base, "This deposit is already closed") if closed_on
      errors.add(:count, "must be between 1 and #{period_months - paid_count}") unless count.between?(1, period_months - paid_count)
      errors.add(:date, "must be before the maturity date") if date >= maturity_date
      errors.add(:date, "cannot be before the last collection") if date < (installments.maximum(:paid_on) || date)
      problem = society.books_date_problem(date)
      errors.add(:date, problem) if problem
      raise_if_errors!
    end

    def start_date_within_books
      return if start_date.nil? || start_date >= society.books_start_date

      errors.add(:start_date, "cannot be before the books start date")
    end
end

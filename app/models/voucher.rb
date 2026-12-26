class Voucher < ApplicationRecord
  include SocietyOwned

  NUMBER_PREFIX = "V"
  AMOUNT_LIMIT = 1_000_000_000_000
  AMOUNT_FORMAT = /\A\d+(\.\d{1,2})?\z/

  enum :kind, { money_in: "money_in", money_out: "money_out", transfer: "transfer", adjustment: "adjustment" }

  belongs_to :created_by, class_name: "User"
  belongs_to :reversal_of, class_name: "Voucher", optional: true
  belongs_to :source, polymorphic: true, optional: true
  belongs_to :member, optional: true
  has_one :reversal, class_name: "Voucher", foreign_key: :reversal_of_id, inverse_of: :reversal_of
  has_many :entries, -> { order(:id) }, class_name: "VoucherEntry", inverse_of: :voucher, validate: false

  normalizes :narration, with: ->(narration) { narration.to_s.squish }

  before_validation :summarize_entries, on: :create
  before_validation -> { self.member ||= source.is_a?(Member) ? source : source&.member }, on: :create
  before_create :assign_voucher_number

  validates :narration, :voucher_date, presence: true
  validates :amount, numericality: { greater_than: 0, less_than: AMOUNT_LIMIT }
  validates :reversal_of_id, uniqueness: { message: "has already been reversed" }, allow_nil: true
  validate :entries_balance
  validate :date_within_books, if: :voucher_date
  validate :reversal_is_allowed

  scope :between, ->(from, to) { where(voucher_date: from..to) }
  scope :search, ->(query) {
    where("vouchers.narration ILIKE :pattern OR vouchers.voucher_number ILIKE :pattern",
          pattern: "%#{sanitize_sql_like(query.to_s.strip)}%")
  }

  def self.post!(society:, created_by:, voucher_date:, narration:, entries:, **links)
    voucher = society.vouchers.new(created_by: created_by, voucher_date: voucher_date, narration: narration, **links)
    entries.each { |entry| voucher.entries.build(society: society, **entry) }
    voucher.save!
    voucher
  end

  def self.post_manual!(debit_ledger:, credit_ledger:, amount:, **details)
    exact_amount = parse_amount(amount) || 0
    ensure_open_to_manual_entry!(debit_ledger: debit_ledger, credit_ledger: credit_ledger)
    post!(**details, entries: [ { ledger: debit_ledger, debit: exact_amount }, { ledger: credit_ledger, credit: exact_amount } ])
  end

  def self.parse_amount(raw_amount)
    raw_amount.to_s.to_d if raw_amount.to_s.match?(AMOUNT_FORMAT)
  end

  def self.money_totals
    totals = where(kind: %w[money_in money_out]).group(:kind).sum(:amount)
    { money_in: totals.fetch("money_in", 0.to_d), money_out: totals.fetch("money_out", 0.to_d) }
  end

  def self.ensure_open_to_manual_entry!(ledgers)
    voucher = new
    ledgers.each do |side, ledger|
      voucher.errors.add(side, "is not open to manual entries") unless ledger.open_to_manual_entry?
    end
    voucher.errors.add(:credit_ledger, "must be different from the debit ledger") if ledgers.values.uniq.one?
    raise ActiveRecord::RecordInvalid, voucher if voucher.errors.any?
  end
  private_class_method :ensure_open_to_manual_entry!

  def readonly? = persisted?

  def reverse!(created_by:, reason: nil)
    transaction do
      reversal = post_reversal!(created_by: created_by, reason: reason)
      source.undo_voucher!(self) if source.respond_to?(:undo_voucher!)
      reversal
    end
  end

  def post_reversal!(created_by:, reason: nil)
    transaction do
      lock!
      self.class.post!(
        society: society, created_by: created_by, voucher_date: Date.current, reversal_of: self, source: source, member: member,
        narration: [ "Reversal of #{voucher_number}", reason.presence ].compact.join(": "),
        entries: entries.includes(:ledger).map(&:reversed_attributes)
      )
    end
  end

  private
    def summarize_entries
      money_entries = entries.select { |entry| entry.ledger.holds_money? }
      net_money = money_entries.sum(0.to_d, &:net_debit)
      self.kind = kind_for(net_money, money_entries)
      self.amount = net_money.zero? ? entries.sum(0.to_d, &:debit) : net_money.abs
    end

    def kind_for(net_money, money_entries)
      return :money_in if net_money.positive?
      return :money_out if net_money.negative?

      money_entries.any? ? :transfer : :adjustment
    end

    def assign_voucher_number
      self.voucher_number = NumberSequence.next_number!(society, NUMBER_PREFIX)
    end

    def entries_balance
      errors.add(:entries, "must each be a debit or a credit above zero") unless entries.all?(&:one_sided?)
      errors.add(:entries, "must have equal debits and credits") unless entries.sum(0.to_d, &:net_debit).zero?
    end

    def date_within_books
      problem = society.books_date_problem(voucher_date)
      errors.add(:voucher_date, problem) if problem
    end

    def reversal_is_allowed
      errors.add(:reversal_of_id, "is itself a reversal") if reversal_of&.reversal_of_id
    end
end

class MemberVoucher < ApplicationRecord
  include SocietyOwned

  NUMBER_PREFIX = "MV"
  NOTE_VALUES = [ 2000, 1000, 500, 200, 100, 50, 20, 10, 5, 2, 1 ].freeze
  POSTED_ATTRIBUTES = %w[member_id account_ledger_id pay_ledger_id voucher_type amount].freeze

  enum :voucher_type, { credit: "credit", debit: "debit" }, validate: true
  enum :status, { pending: "pending", paid: "paid" }

  belongs_to :member
  belongs_to :account_ledger, class_name: "Ledger"
  belongs_to :pay_ledger, class_name: "Ledger"
  belongs_to :posted_voucher, class_name: "Voucher", optional: true
  has_many :vouchers, as: :source, dependent: :restrict_with_error

  normalizes :narration, :cheque_number, :account_number, with: ->(text) { text.to_s.squish.presence }

  validates :voucher_date, presence: true
  validates :amount, numericality: { greater_than: 0, less_than: Voucher::AMOUNT_LIMIT }
  validate :account_accepts_member_vouchers
  validate :notes_match_amount, if: -> { notes.present? }

  before_validation :keep_payment_details_consistent
  before_create :assign_number
  before_destroy :ensure_pending, prepend: true

  scope :search, ->(query) {
    joins(:member).where(
      "member_vouchers.voucher_number ILIKE :pattern OR members.full_name ILIKE :pattern OR member_vouchers.narration ILIKE :pattern",
      pattern: "%#{sanitize_sql_like(query.to_s.strip)}%"
    )
  }

  def self.summary
    { counts: { all: count, pending: pending.count, paid: paid.count },
      totals: { pending: pending.sum(:amount), credit: paid.credit.sum(:amount), debit: paid.debit.sum(:amount) } }
  end

  def pay!(on:, created_by:)
    with_lock do
      errors.add(:base, "#{voucher_number} is already paid") if paid?
      problem = society.books_date_problem(on)
      errors.add(:date, problem) if problem
      raise_if_errors!
      post_to_books!(on, created_by)
    end
  end

  def revise!(attributes, revised_by:)
    transaction do
      lock!
      previous_voucher = posted_voucher if paid?
      previous_account = [ member, account_ledger ]
      assign_attributes(attributes)
      reposting = previous_voucher && changed.intersect?(POSTED_ATTRIBUTES)
      save!
      if reposting
        previous_voucher.post_reversal!(created_by: revised_by, reason: "#{voucher_number} was corrected")
        post_to_books!(Date.current, revised_by)
        ensure_not_overdrawn!(*previous_account)
      end
    end
  end

  def undo_voucher!(voucher)
    with_lock do
      errors.add(:base, "This entry of #{voucher_number} was already replaced") if voucher.id != posted_voucher_id
      raise_if_errors!
      ensure_not_overdrawn!(member, account_ledger)
      update!(status: :pending, paid_on: nil, posted_voucher: nil)
    end
  end

  private
    def post_to_books!(date, created_by)
      member.lock!
      account_side, pay_side = credit? ? %i[credit debit] : %i[debit credit]
      voucher = Voucher.post!(
        society: society, created_by: created_by, voucher_date: date, source: self,
        narration: [ "#{voucher_number} #{member.full_name}", narration ].compact.join(": "),
        entries: [ { ledger: pay_ledger, pay_side => amount }, { ledger: account_ledger, account_side => amount } ]
      )
      ensure_not_overdrawn!(member, account_ledger)
      update!(status: :paid, paid_on: date, posted_voucher: voucher)
    end

    def ensure_not_overdrawn!(account_holder, ledger)
      return unless ledger.member_balance?

      errors.add(:amount, "would leave #{account_holder.full_name}'s account below zero") if account_holder.account_balance(ledger.code).negative?
      raise_if_errors!
    end

    def keep_payment_details_consistent
      self.notes = (notes.presence || {}).to_h.transform_values { |count| Integer(count.to_s, 10, exception: false) || -1 }
                                         .reject { |_value, count| count.zero? }
      self.notes = {} unless pay_ledger&.subtype_cash?
      self.cheque_number = nil unless pay_ledger&.subtype_bank?
      self.account_number ||= member&.member_number
    end

    def account_accepts_member_vouchers
      errors.add(:account_ledger, "cannot be used for member vouchers") unless account_ledger&.open_to_member_vouchers?
    end

    def notes_match_amount
      valid_notes = notes.all? { |value, count| NOTE_VALUES.include?(value.to_i) && count.positive? }
      return errors.add(:notes, "must be counts of rupee notes and coins") unless valid_notes

      total = notes.sum { |value, count| value.to_i * count }
      errors.add(:notes, "add up to #{total}, not the voucher amount") if amount && total != amount
    end

    def assign_number
      self.voucher_number = NumberSequence.next_number!(society, NUMBER_PREFIX)
    end

    def ensure_pending
      return if pending? && vouchers.none?

      errors.add(:base, "#{voucher_number} has entries in the books, so it cannot be deleted")
      throw :abort
    end

    def raise_if_errors!
      raise ActiveRecord::RecordInvalid, self if errors.any?
    end
end

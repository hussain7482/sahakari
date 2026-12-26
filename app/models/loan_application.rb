class LoanApplication < ApplicationRecord
  include SocietyOwned

  NUMBER_PREFIX = "LA"
  MAX_PERIOD_MONTHS = 120
  MAX_GUARANTORS = 2
  LOAN_TERMS = %w[member_id fixed_deposit_id loan_type amount period_months annual_rate].freeze

  enum :status, { pending: "pending", sanctioned: "sanctioned", rejected: "rejected" }
  enum :loan_type, Loan.loan_types, suffix: :loan, validate: true
  enum :sanctioned_by, { committee: "committee", board: "board" }, prefix: true, validate: { allow_nil: true }

  belongs_to :member
  belongs_to :fixed_deposit, optional: true
  belongs_to :loan, optional: true
  has_many :guarantors, -> { order(:id) }, class_name: "LoanGuarantor", inverse_of: :loan_application, dependent: :destroy

  encrypts :community

  normalizes :purpose, :business_name, with: ->(text) { text.to_s.squish.presence }

  validates :purpose, :application_date, presence: true
  validates :amount, numericality: { greater_than: 0, less_than: Loan::PRINCIPAL_LIMIT }
  validates :period_months, numericality: { only_integer: true, in: 1..MAX_PERIOD_MONTHS }
  validates :annual_rate, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :monthly_income, :family_income, :monthly_expenses, :eligible_amount,
            numericality: { greater_than_or_equal_to: 0, less_than: Voucher::AMOUNT_LIMIT }
  validate :deposit_belongs_to_member
  validate :guarantors_are_acceptable
  validate :sanctioned_terms_are_fixed, on: :update, if: -> { status_in_database == "sanctioned" }

  before_validation :use_society_rate_when_blank, on: :create
  before_create :assign_number
  before_destroy :ensure_no_loan_given, prepend: true

  scope :search, ->(query) {
    joins(:member).where("loan_applications.application_number ILIKE :pattern OR members.full_name ILIKE :pattern",
                         pattern: "%#{sanitize_sql_like(query.to_s.strip)}%")
  }

  def self.summary
    counts = group(:status).count
    { counts: { all: counts.values.sum, **statuses.keys.to_h { |status| [ status.to_sym, counts.fetch(status, 0) ] } },
      pending_amount: pending.sum(:amount) }
  end

  def save_with_guarantors!(guarantor_details)
    transaction do
      save!
      next if guarantor_details.nil?

      guarantors.destroy_all
      guarantor_details.each { |details| guarantors.build(society: society, **details) }
      save!
    end
  end

  def sanction!(on:, by:, terms:, pay_ledger:, created_by:)
    with_lock do
      ensure_status!("pending")
      errors.add(:date, "cannot be before the application date") if on < application_date
      raise_if_errors!
      given_loan = society.loans.new(loan_type: loan_type, member: member, fixed_deposit: fixed_deposit, start_date: on, **terms)
      given_loan.give!(pay_ledger: pay_ledger, created_by: created_by)
      update!(status: :sanctioned, sanctioned_on: on, sanctioned_by: by, loan: given_loan)
    end
  end

  def reject!(reason:)
    with_lock do
      ensure_status!("pending")
      update!(status: :rejected, rejection_reason: reason.presence)
    end
  end

  def reconsider!
    with_lock do
      ensure_status!("rejected")
      update!(status: :pending, rejection_reason: nil)
    end
  end

  def loans_guaranteed_by_applicant
    society.loans.running.where(id: society.loan_applications.joins(:guarantors).where(loan_guarantors: { member_id: member_id }).select(:loan_id))
  end

  private
    def ensure_status!(expected)
      errors.add(:base, "#{application_number} is #{status}, not #{expected}") unless status == expected
      raise_if_errors!
    end

    def use_society_rate_when_blank
      return unless annual_rate_before_type_cast.nil?

      self.annual_rate = fixed_deposit ? fixed_deposit.annual_rate + society.fd_loan_rate_premium : society.loan_interest_rate
    end

    def deposit_belongs_to_member
      return errors.add(:fixed_deposit, "is only for loans against a deposit") if personal_loan? && fixed_deposit
      return unless fixed_deposit_loan?

      errors.add(:fixed_deposit, "must be a deposit of this member") unless fixed_deposit && fixed_deposit.member_id == member_id
    end

    def guarantors_are_acceptable
      errors.add(:guarantors, "can be at most #{MAX_GUARANTORS}") if guarantors.size > MAX_GUARANTORS
      member_ids = guarantors.filter_map(&:member_id)
      errors.add(:guarantors, "cannot include the applicant") if member_ids.include?(member_id)
      errors.add(:guarantors, "cannot be the same member twice") if member_ids.uniq.size < member_ids.size
    end

    def sanctioned_terms_are_fixed
      changed_terms = changed & LOAN_TERMS
      errors.add(:base, "The loan is already given, so these cannot change: #{changed_terms.join(', ')}") if changed_terms.any?
    end

    def assign_number
      self.application_number = NumberSequence.next_number!(society, NUMBER_PREFIX)
    end

    def ensure_no_loan_given
      return if loan_id.nil?

      errors.add(:base, "A loan was given for #{application_number}, so it cannot be deleted")
      throw :abort
    end

    def raise_if_errors!
      raise ActiveRecord::RecordInvalid, self if errors.any?
    end
end

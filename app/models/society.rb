class Society < ApplicationRecord
  has_many :roles, dependent: :restrict_with_error
  has_many :users, dependent: :restrict_with_error
  has_many :ledgers, dependent: :restrict_with_error
  has_many :number_sequences, dependent: :restrict_with_error
  has_many :rate_slabs, dependent: :restrict_with_error
  has_many :members, dependent: :restrict_with_error
  has_many :vouchers, dependent: :restrict_with_error
  has_many :fixed_deposits, dependent: :restrict_with_error
  has_many :recurring_deposits, dependent: :restrict_with_error
  has_many :loans, dependent: :restrict_with_error
  has_many :loan_applications, dependent: :restrict_with_error
  has_many :member_vouchers, dependent: :restrict_with_error

  normalizes :code, with: ->(code) { code.to_s.strip.downcase }

  validates :name, presence: true
  validates :code, presence: true, uniqueness: true,
                   format: { with: /\A[a-z0-9][a-z0-9-]{1,30}\z/, message: "use lowercase letters, digits and hyphens (2-31 characters)" }
  validates :books_start_date, presence: true
  validates :financial_year_start_month, inclusion: { in: 1..12 }
  validates :loan_interest_rate, :fd_loan_rate_premium, :fd_loan_limit_percent, :early_closure_rate_cut,
            :share_money_amount, :admission_fee, numericality: { greater_than_or_equal_to: 0 }
  validates :loan_interest_rate, :fd_loan_rate_premium, :fd_loan_limit_percent, :early_closure_rate_cut,
            numericality: { less_than_or_equal_to: 100 }

  def update_settings!(details:, rates: {})
    transaction do
      lock!
      update!(details)
      rates.each { |deposit_type, slabs| replace_rate_slabs!(deposit_type, slabs) }
    end
  end

  def built_in_ledger(code) = ledgers.find_by!(code: code)

  def financial_year_start(date)
    year = date.month >= financial_year_start_month ? date.year : date.year - 1
    Date.new(year, financial_year_start_month, 1)
  end

  def books_date_problem(date)
    return "cannot be in the future" if date.future?

    "cannot be before the books start date" if date < books_start_date
  end

  private
    def replace_rate_slabs!(deposit_type, slabs)
      rate_slabs.where(deposit_type: deposit_type).delete_all
      slabs.each { |slab| rate_slabs.create!(slab.to_h.merge(deposit_type: deposit_type)) }
    end
end

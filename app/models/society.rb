class Society < ApplicationRecord
  has_many :roles, dependent: :restrict_with_error
  has_many :users, dependent: :restrict_with_error
  has_many :ledgers, dependent: :restrict_with_error
  has_many :number_sequences, dependent: :restrict_with_error
  has_many :rate_slabs, dependent: :restrict_with_error
  has_many :members, dependent: :restrict_with_error

  normalizes :code, with: ->(code) { code.to_s.strip.downcase }

  validates :name, presence: true
  validates :code, presence: true, uniqueness: true,
                   format: { with: /\A[a-z0-9][a-z0-9-]{1,30}\z/, message: "use lowercase letters, digits and hyphens (2-31 characters)" }
  validates :books_start_date, presence: true
  validates :financial_year_start_month, inclusion: { in: 1..12 }
  validates :loan_interest_rate, :fd_loan_rate_premium, :fd_loan_limit_percent, :early_closure_rate_cut,
            :share_money_amount, :admission_fee, numericality: { greater_than_or_equal_to: 0 }
  validates :fd_loan_limit_percent, numericality: { less_than_or_equal_to: 100 }
end

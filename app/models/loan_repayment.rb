class LoanRepayment < ApplicationRecord
  include SocietyOwned

  belongs_to :loan, inverse_of: :repayments
  belongs_to :voucher
end

class LoanGuarantor < ApplicationRecord
  include SocietyOwned

  belongs_to :loan_application, inverse_of: :guarantors
  belongs_to :member, optional: true

  normalizes :name, with: ->(name) { name.to_s.squish }
  normalizes :phone, with: ->(digits) { digits.to_s.gsub(/\D/, "").presence }

  before_validation -> { self.name = member.full_name if member }

  validates :name, presence: true
  validates :phone, format: { with: Member::INDIAN_MOBILE_FORMAT }, allow_nil: true
end

class Member < ApplicationRecord
  include SocietyOwned

  NUMBER_PREFIX = "M"
  AADHAAR_FORMAT = /\A\d{12}\z/
  PAN_FORMAT = /\A[A-Z]{5}\d{4}[A-Z]\z/
  INDIAN_MOBILE_FORMAT = /\A[6-9]\d{9}\z/
  PINCODE_FORMAT = /\A\d{6}\z/
  VISIBLE_KYC_DIGITS = 4

  enum :status, { active: "active", closed: "closed" }
  enum :gender, { male: "male", female: "female", other: "other" }, validate: { allow_nil: true }

  encrypts :aadhaar_number, deterministic: true
  encrypts :pan_number, deterministic: true

  normalizes :full_name, :guardian_name, :nominee_name, with: ->(name) { name.to_s.squish }
  normalizes :aadhaar_number, :phone, :pincode, with: ->(digits) { digits.to_s.gsub(/\D/, "").presence }
  normalizes :pan_number, with: ->(pan) { pan.to_s.strip.upcase.presence }
  normalizes :email, with: ->(email) { email.to_s.strip.downcase.presence }

  validates :full_name, presence: true
  validates :joined_on, presence: true
  validates :aadhaar_number, format: { with: AADHAAR_FORMAT }, uniqueness: { scope: :society_id }, allow_nil: true
  validates :pan_number, format: { with: PAN_FORMAT }, uniqueness: { scope: :society_id }, allow_nil: true
  validates :phone, format: { with: INDIAN_MOBILE_FORMAT }, allow_nil: true
  validates :pincode, format: { with: PINCODE_FORMAT }, allow_nil: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true

  before_validation -> { self.joined_on ||= Date.current }, on: :create
  before_create :assign_member_number

  scope :search, ->(query) {
    pattern = "%#{sanitize_sql_like(query.to_s.strip)}%"
    where("members.full_name ILIKE :pattern OR members.member_number ILIKE :pattern OR members.phone LIKE :pattern",
          pattern: pattern)
  }

  def masked_aadhaar_number
    "XXXX-XXXX-#{aadhaar_number.last(VISIBLE_KYC_DIGITS)}" if aadhaar_number
  end

  def masked_pan_number
    "XXXXXX#{pan_number.last(VISIBLE_KYC_DIGITS)}" if pan_number
  end

  private
    def assign_member_number
      self.member_number = NumberSequence.next_number!(society, NUMBER_PREFIX)
    end
end

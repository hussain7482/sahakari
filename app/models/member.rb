class Member < ApplicationRecord
  include SocietyOwned

  NUMBER_PREFIX = "M"
  AADHAAR_FORMAT = /\A\d{12}\z/
  PAN_FORMAT = /\A[A-Z]{5}\d{4}[A-Z]\z/
  INDIAN_MOBILE_FORMAT = /\A[6-9]\d{9}\z/
  PINCODE_FORMAT = /\A\d{6}\z/
  VOTER_ID_FORMAT = /\A[A-Z]{3}\d{7}\z/
  BANK_ACCOUNT_FORMAT = /\A\d{9,18}\z/
  IFSC_FORMAT = /\A[A-Z]{4}0[A-Z0-9]{6}\z/
  VISIBLE_KYC_DIGITS = 4
  ADULT_AGE = 18

  has_many :fixed_deposits, dependent: :restrict_with_error
  has_many :recurring_deposits, dependent: :restrict_with_error
  has_many :loans, dependent: :restrict_with_error
  has_many :loan_applications, dependent: :restrict_with_error
  has_many :member_vouchers, dependent: :restrict_with_error
  has_many :vouchers, as: :source, dependent: :restrict_with_error

  enum :status, { active: "active", closed: "closed" }
  enum :gender, { male: "male", female: "female", other: "other" }, validate: { allow_nil: true }

  enum :membership_type, { regular: "regular", associate: "associate", nominal: "nominal" }, suffix: :membership, validate: true
  enum :marital_status, { single: "single", married: "married", widowed: "widowed", divorced: "divorced" },
       validate: { allow_nil: true }

  encrypts :voter_id_number, :ration_card_number, :bank_account_number
  encrypts :aadhaar_number, deterministic: true
  encrypts :pan_number, deterministic: true

  normalizes :full_name, :guardian_name, :nominee_name, :nominee_guardian_name, with: ->(name) { name.to_s.squish }
  normalizes :aadhaar_number, :phone, :alternate_phone, :nominee_phone, :pincode, :bank_account_number, with: ->(digits) { digits.to_s.gsub(/\D/, "").presence }
  normalizes :pan_number, :voter_id_number, :bank_ifsc, with: ->(code) { code.to_s.strip.upcase.presence }
  normalizes :email, with: ->(email) { email.to_s.strip.downcase.presence }

  validates :full_name, presence: true
  validates :joined_on, presence: true
  validates :aadhaar_number, format: { with: AADHAAR_FORMAT }, uniqueness: { scope: :society_id }, allow_nil: true
  validates :pan_number, format: { with: PAN_FORMAT }, uniqueness: { scope: :society_id }, allow_nil: true
  validates :voter_id_number, format: { with: VOTER_ID_FORMAT }, allow_nil: true
  validates :bank_account_number, format: { with: BANK_ACCOUNT_FORMAT }, allow_nil: true
  validates :bank_ifsc, presence: true, if: :bank_account_number
  validates :bank_ifsc, format: { with: IFSC_FORMAT }, allow_nil: true
  validates :nominee_guardian_name, presence: true, if: :nominee_is_minor?
  validate :member_is_adult, if: :will_save_change_to_date_of_birth?
  validate :nominee_is_born, if: :nominee_date_of_birth
  validates :phone, :alternate_phone, :nominee_phone, format: { with: INDIAN_MOBILE_FORMAT }, allow_nil: true
  validates :pincode, format: { with: PINCODE_FORMAT }, allow_nil: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true

  before_validation -> { self.joined_on ||= Date.current }, on: :create
  before_create :assign_member_number

  before_save -> { self.aadhaar_last_four = aadhaar_number&.last(VISIBLE_KYC_DIGITS) }, if: :will_save_change_to_aadhaar_number?

  scope :search, ->(query, full_kyc: false) {
    text = query.to_s.strip
    digits = digits_in(text)
    matches = where("members.full_name ILIKE :pattern OR members.member_number ILIKE :pattern OR members.village ILIKE :pattern",
                    pattern: "%#{sanitize_sql_like(text)}%")
    matches = matches.or(where("members.phone LIKE ?", "%#{digits}%")) if digits
    matches = matches.or(where(aadhaar_last_four: digits)) if digits&.length == VISIBLE_KYC_DIGITS
    next matches unless full_kyc

    matches = matches.or(where(aadhaar_number: digits)) if digits&.match?(AADHAAR_FORMAT)
    text.upcase.match?(PAN_FORMAT) ? matches.or(where(pan_number: text.upcase)) : matches
  }

  def self.digits_in(text) = (text.gsub(/\D/, "") if text.match?(/\A\d[\d\s-]*\z/))

  def join!(share_money:, admission_fee:, pay_ledger:, received_by:)
    amounts = { share_money: Voucher.parse_amount(share_money), admission_fee: Voucher.parse_amount(admission_fee) }
    transaction do
      ensure_joining_money_valid!(amounts)
      save!
      post_joining_voucher!(amounts, pay_ledger, received_by) if amounts.values.sum.positive?
    end
  end

  def matched_on(query)
    text = query.to_s.strip
    digits = self.class.digits_in(text)
    return "pan" if pan_number && text.upcase == pan_number
    return unless digits
    return "aadhaar" if [ aadhaar_number, aadhaar_last_four ].compact.include?(digits)
    "phone" if phone&.include?(digits)
  end

  def share_money = account_balance(Ledger::SHARE_CAPITAL)

  def savings_balance = account_balance(Ledger::SAVINGS)

  def account_balance(ledger_code)
    VoucherEntry.joins(:ledger, :voucher).where(vouchers: { member_id: id }, ledgers: { code: ledger_code })
                .sum("voucher_entries.credit - voucher_entries.debit")
  end

  def masked_kyc(attribute)
    value = public_send(attribute)
    "#{'X' * [ value.length - VISIBLE_KYC_DIGITS, 0 ].max}#{value.last(VISIBLE_KYC_DIGITS)}" if value
  end

  def masked_aadhaar_number
    "XXXX-XXXX-#{aadhaar_number.last(VISIBLE_KYC_DIGITS)}" if aadhaar_number
  end

  private
    def ensure_joining_money_valid!(amounts)
      validate
      amounts.each { |field, amount| errors.add(field, "must be zero or more") if amount.nil? }
      if amounts.values.all?
        errors.add(:share_money, "is not collected from nominal members") if nominal_membership? && amounts[:share_money].positive?
        problem = joined_on && amounts.values.sum.positive? && society.books_date_problem(joined_on)
        errors.add(:joined_on, problem) if problem
      end
      raise ActiveRecord::RecordInvalid, self if errors.any?
    end

    def post_joining_voucher!(amounts, pay_ledger, received_by)
      credits = { Ledger::SHARE_CAPITAL => amounts[:share_money], Ledger::ADMISSION_FEES => amounts[:admission_fee] }
                  .select { |_code, amount| amount.positive? }
                  .map { |code, amount| { ledger: society.built_in_ledger(code), credit: amount } }
      Voucher.post!(
        society: society, created_by: received_by, voucher_date: joined_on, source: self,
        narration: "Joining money from #{full_name} (#{member_number})",
        entries: [ { ledger: pay_ledger, debit: amounts.values.sum }, *credits ]
      )
    end

    def member_is_adult
      return unless date_of_birth

      errors.add(:date_of_birth, "must be at least #{ADULT_AGE} years ago") if date_of_birth > ADULT_AGE.years.ago.to_date
    end

    def nominee_is_minor?
      nominee_date_of_birth.present? && nominee_date_of_birth > ADULT_AGE.years.ago.to_date
    end

    def nominee_is_born
      errors.add(:nominee_date_of_birth, "cannot be in the future") if nominee_date_of_birth.future?
    end

    def assign_member_number
      self.member_number = NumberSequence.next_number!(society, NUMBER_PREFIX)
    end
end

class Ledger < ApplicationRecord
  include SocietyOwned
  enum :ledger_type, { asset: "asset", liability: "liability", income: "income", expense: "expense" }, validate: true
  enum :subtype, { cash: "cash", bank: "bank" }, prefix: true, validate: { allow_nil: true }

  has_many :voucher_entries, dependent: :restrict_with_error

  scope :holding_money, -> { where(active: true).where.not(subtype: nil) }
  scope :with_net_debit, -> {
    select("ledgers.*", "(SELECT COALESCE(SUM(debit - credit), 0) FROM voucher_entries " \
                        "WHERE voucher_entries.ledger_id = ledgers.id) AS net_debit")
  }

  CODE_PREFIX = "L"
  FIXED_DEPOSITS = "L-fd"
  RECURRING_DEPOSITS = "L-rd"
  LOANS = "L-loans"
  SAVINGS = "L-savings"
  LOAN_INTEREST = "L-loanint"
  DEPOSIT_INTEREST = "L-depint"
  SHARE_CAPITAL = "L-share"
  ADMISSION_FEES = "L-admission"
  MEMBER_BALANCES = [ SAVINGS, SHARE_CAPITAL ].freeze
  OPENING_BALANCE_LIMIT = 1_000_000_000_000

  normalizes :name, with: ->(name) { name.to_s.squish }

  validates :code, :name, presence: true
  validates :code, uniqueness: { scope: :society_id }
  validates :name, uniqueness: { scope: :society_id, case_sensitive: false }
  validates :opening_balance, numericality: { greater_than: -OPENING_BALANCE_LIMIT, less_than: OPENING_BALANCE_LIMIT }
  validate :only_assets_hold_money
  validate :built_in_name_is_fixed, on: :update

  before_validation :prepare_custom_ledger, on: :create, unless: :system_locked?
  before_destroy :ensure_deletable

  # code, name, type, subtype, manual entry allowed
  BUILT_IN = [
    [ "L-cash",       "Cash in Hand",                 "asset",     "cash", false ],
    [ "L-bank",       "Bank",                         "asset",     "bank", false ],
    [ "L-loans",      "Loans to Members",             "asset",     nil,    true ],
    [ "L-furniture",  "Furniture & Fixtures",         "asset",     nil,    true ],
    [ "L-computers",  "Computers & Equipment",        "asset",     nil,    true ],
    [ "L-fd",         "Members' Fixed Deposits",      "liability", nil,    false ],
    [ "L-rd",         "Members' Recurring Deposits",  "liability", nil,    false ],
    [ "L-savings",    "Members' Savings Accounts",   "liability", nil,    false ],
    [ "L-share",      "Share Capital",                "liability", nil,    true ],
    [ "L-reserve",    "Reserve Fund",                 "liability", nil,    true ],
    [ "L-loanint",    "Interest on Loans",            "income",    nil,    true ],
    [ "L-admission",  "Admission Fees",               "income",    nil,    true ],
    [ "L-bankint",    "Interest from Bank",           "income",    nil,    true ],
    [ "L-otherinc",   "Other Income",                 "income",    nil,    true ],
    [ "L-depint",     "Interest on Deposits",         "expense",   nil,    true ],
    [ "L-salary",     "Salaries",                     "expense",   nil,    true ],
    [ "L-rent",       "Rent",                         "expense",   nil,    true ],
    [ "L-power",      "Electricity",                  "expense",   nil,    true ],
    [ "L-stationery", "Stationery & Printing",        "expense",   nil,    true ],
    [ "L-otherexp",   "Other Expenses",               "expense",   nil,    true ]
  ].freeze

  # opening_balances: { "L-cash" => 5000, ... } (optional)
  def self.seed_defaults_for!(society, opening_balances = {})
    BUILT_IN.each do |code, name, type, subtype, manual|
      society.ledgers.create!(
        code: code, name: name, ledger_type: type, subtype: subtype,
        manual_entry_allowed: manual, system_locked: true,
        opening_balance: opening_balances.fetch(code, 0)
      )
    end
  end

  def holds_money? = subtype.present?

  def open_to_manual_entry? = active? && (holds_money? || manual_entry_allowed?)

  def member_balance? = MEMBER_BALANCES.include?(code)

  def open_to_member_vouchers?
    member_balance? || (open_to_manual_entry? && !holds_money? && code != LOANS)
  end

  def on_natural_side(net_debit) = asset? || expense? ? net_debit : -net_debit

  def balance
    opening_balance + on_natural_side(has_attribute?(:net_debit) ? self[:net_debit] : voucher_entries.net_debit)
  end

  private
    def prepare_custom_ledger
      self.code ||= NumberSequence.next_number!(society, CODE_PREFIX)
      self.manual_entry_allowed = subtype.nil?
    end

    def only_assets_hold_money
      errors.add(:subtype, "is only for asset ledgers") if subtype.present? && !asset?
    end

    def built_in_name_is_fixed
      errors.add(:name, "cannot be changed for a built-in ledger") if system_locked? && will_save_change_to_name?
    end

    def ensure_deletable
      errors.add(:base, "Built-in ledgers cannot be deleted") if system_locked?
      errors.add(:base, "Set the opening balance to zero before deleting this ledger") unless opening_balance.zero?
      throw :abort if errors.any?
    end
end

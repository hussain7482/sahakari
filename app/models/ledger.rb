class Ledger < ApplicationRecord
  include SocietyOwned
  enum :ledger_type, { asset: "asset", liability: "liability", income: "income", expense: "expense" }
  enum :subtype, { cash: "cash", bank: "bank" }, prefix: true

  validates :code, :name, presence: true
  validates :code, uniqueness: { scope: :society_id }

  # code, name, type, subtype, manual entry allowed
  BUILT_IN = [
    [ "L-cash",       "Cash in Hand",                 "asset",     "cash", false ],
    [ "L-bank",       "Bank",                         "asset",     "bank", false ],
    [ "L-loans",      "Loans to Members",             "asset",     nil,    true ],
    [ "L-furniture",  "Furniture & Fixtures",         "asset",     nil,    true ],
    [ "L-computers",  "Computers & Equipment",        "asset",     nil,    true ],
    [ "L-fd",         "Members' Fixed Deposits",      "liability", nil,    false ],
    [ "L-rd",         "Members' Recurring Deposits",  "liability", nil,    false ],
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
end

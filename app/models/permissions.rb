# The fixed list of permission keys. Societies cannot invent new ones;
# they only choose which keys each of their roles gets.
module Permissions
  ALL = %w[
    members.create members.edit members.view_kyc
    deposits.open deposits.close_early deposits.pay_out
    rd.collect
    loans.give loans.repay loans.write_off
    vouchers.post_manual vouchers.reverse
    ledgers.manage
    reports.view daybook.view
    rates.manage users.manage roles.manage
  ].freeze

  # Starter roles copied into every new society. The society can change them afterwards.
  STARTER_ROLES = {
    "Admin"      => ALL,
    "Accountant" => ALL - %w[rates.manage users.manage roles.manage],
    "Cashier"    => %w[members.create members.edit deposits.open rd.collect loans.give loans.repay],
    "Viewer"     => %w[reports.view daybook.view]
  }.freeze
end

class VoucherEntry < ApplicationRecord
  include SocietyOwned

  belongs_to :voucher, inverse_of: :entries
  belongs_to :ledger

  scope :between, ->(from, to) { joins(:voucher).merge(Voucher.between(from, to)) }
  scope :with_running_net, -> {
    joins(:voucher)
      .select("voucher_entries.*",
              "SUM(voucher_entries.debit - voucher_entries.credit) OVER " \
              "(ORDER BY vouchers.voucher_date, vouchers.id, voucher_entries.id) AS running_net")
      .order("vouchers.voucher_date", "vouchers.id", "voucher_entries.id")
  }

  def self.net_debit = sum("voucher_entries.debit - voucher_entries.credit")

  def readonly? = persisted?

  def net_debit = debit - credit

  def one_sided? = [ debit, credit ].min.zero? && [ debit, credit ].max.positive?

  def reversed_attributes
    { ledger: ledger, debit: credit, credit: debit }
  end
end

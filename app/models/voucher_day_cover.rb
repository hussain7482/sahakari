class VoucherDayCover
  attr_reader :date, :vouchers

  def initialize(vouchers, date)
    @date = date
    @vouchers = vouchers.paid.where(paid_on: date).includes(:member, :account_ledger, :pay_ledger).order(:id).to_a
  end

  def totals
    { credit: totals_for(vouchers.select(&:credit?)), debit: totals_for(vouchers.select(&:debit?)) }
  end

  private
    def totals_for(group)
      cash, bank = group.partition { |voucher| voucher.pay_ledger.subtype_cash? }
      { count: group.size, amount: sum(group), cash: sum(cash), bank: sum(bank) }
    end

    def sum(group) = group.sum(0.to_d, &:amount)
end

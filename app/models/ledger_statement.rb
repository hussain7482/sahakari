class LedgerStatement
  def initialize(ledger, from: nil, to: nil)
    @ledger = ledger
    @from = from
    @to = to
  end

  def entries
    @ledger.voucher_entries.between(@from, @to).with_running_net.preload(voucher: { entries: :ledger })
  end

  def opening_balance
    @opening_balance ||= @from ? balance_until(@from.prev_day) : @ledger.opening_balance
  end

  def closing_balance = balance_until(@to)

  def running_balance(entry)
    opening_balance + @ledger.on_natural_side(entry.running_net)
  end

  private
    def balance_until(date)
      @ledger.opening_balance + @ledger.on_natural_side(@ledger.voucher_entries.between(nil, date).net_debit)
    end
end

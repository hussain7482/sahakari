class ProfitAndLoss
  def initialize(society, from:, to:)
    @society = society
    @from = from
    @to = to
  end

  def net = opening_net - entries_net_debit

  private
    def entries_net_debit
      VoucherEntry.joins(:ledger).where(society: @society, ledgers: { ledger_type: %w[income expense] })
                  .between(@from, @to).net_debit
    end

    def opening_net
      return 0.to_d unless @society.books_start_date.between?(@from, @to)
      openings = @society.ledgers.where(ledger_type: %w[income expense]).group(:ledger_type).sum(:opening_balance)
      openings.fetch("income", 0.to_d) - openings.fetch("expense", 0.to_d)
    end
end

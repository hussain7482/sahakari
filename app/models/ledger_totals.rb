class LedgerTotals
  Line = Data.define(:ledger, :amount)

  def initialize(society, ledger_type:, from:, to:, include_opening:)
    @society = society
    @ledger_type = ledger_type
    @from = from
    @to = to
    @include_opening = include_opening
  end

  def lines
    @lines ||= ledgers.map { |ledger| Line.new(ledger, amount_for(ledger)) }.reject { |line| line.amount.zero? }
  end

  def total = lines.sum(0.to_d, &:amount)

  private
    def ledgers = @society.ledgers.where(ledger_type: @ledger_type).order(:id)

    def amount_for(ledger)
      movement = ledger.on_natural_side(net_debits.fetch(ledger.id, 0.to_d))
      @include_opening ? movement + ledger.opening_balance : movement
    end

    def net_debits
      @net_debits ||= VoucherEntry.joins(:ledger).where(society: @society, ledgers: { ledger_type: @ledger_type })
                                  .between(@from, @to).group(:ledger_id).net_debit
    end
end

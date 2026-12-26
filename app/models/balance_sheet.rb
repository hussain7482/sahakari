class BalanceSheet
  attr_reader :date

  def initialize(society, date)
    @society = society
    @date = date
  end

  def assets = @assets ||= totals_for("asset")
  def liabilities = @liabilities ||= totals_for("liability")
  def profit = @profit ||= ProfitAndLoss.new(@society, to: @date).net
  def opening_difference = assets.total - liabilities.total - profit
  def total_liabilities = liabilities.total + profit + opening_difference

  private
    def totals_for(ledger_type)
      LedgerTotals.new(@society, ledger_type: ledger_type, from: nil, to: @date, include_opening: true)
    end
end

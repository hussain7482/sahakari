class ProfitAndLoss
  attr_reader :from, :to

  def initialize(society, to:, from: nil)
    @society = society
    @from = from
    @to = to
  end

  def income = @income ||= totals_for("income")
  def expense = @expense ||= totals_for("expense")
  def net = income.total - expense.total

  private
    def totals_for(ledger_type)
      LedgerTotals.new(@society, ledger_type: ledger_type, from: @from, to: @to, include_opening: covers_books_start?)
    end

    def covers_books_start? = @from.nil? || @society.books_start_date.between?(@from, @to)
end

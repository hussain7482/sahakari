module LedgerLineResponses
  private
    def ledger_lines_json(totals)
      totals.lines.map { |line| { ledger: line.ledger.as_json(only: %i[id code name]), amount: line.amount } }
    end
end

module Ledgers
  class StatementsController < AuthenticatedController
    include DateParams

    def show
      ledger = authorize policy_scope(Ledger).find(params[:ledger_id]), :statement?
      statement = LedgerStatement.new(ledger, from: date_param(:from), to: date_param(:to))
      render_paginated(
        statement.entries,
        ledger: ledger.as_json(only: %i[id code name ledger_type subtype]),
        opening_balance: statement.opening_balance,
        closing_balance: statement.closing_balance
      ) { |entry| statement_line_json(entry, statement) }
    end

    private
      def statement_line_json(entry, statement)
        entry.as_json(only: %i[debit credit]).merge(
          balance: statement.running_balance(entry),
          voucher: entry.voucher.as_json(only: %i[id voucher_number voucher_date kind narration]),
          other_ledgers: other_ledger_names(entry)
        )
      end

      def other_ledger_names(entry)
        entry.voucher.entries.map(&:ledger).reject { |ledger| ledger.id == entry.ledger_id }.map(&:name).uniq
      end
  end
end

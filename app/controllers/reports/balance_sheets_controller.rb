module Reports
  class BalanceSheetsController < AuthenticatedController
    include DateParams
    include LedgerLineResponses

    def show
      authorize :report
      sheet = BalanceSheet.new(Current.society, date_param(:on) || Date.current)
      render json: {
        on: sheet.date, assets: ledger_lines_json(sheet.assets), total_assets: sheet.assets.total,
        liabilities: ledger_lines_json(sheet.liabilities), profit: sheet.profit,
        opening_difference: sheet.opening_difference, total_liabilities: sheet.total_liabilities
      }
    end
  end
end

module Reports
  class ProfitAndLossesController < AuthenticatedController
    include DateParams
    include LedgerLineResponses

    def show
      authorize :report
      to = date_param(:to) || Date.current
      from = date_param(:from) || Current.society.financial_year_start(to)
      return render_reversed_dates if from > to

      render json: report_json(ProfitAndLoss.new(Current.society, from: from, to: to))
    end

    private
      def report_json(report)
        { from: report.from, to: report.to,
          income: ledger_lines_json(report.income), total_income: report.income.total,
          expense: ledger_lines_json(report.expense), total_expense: report.expense.total,
          net: report.net }
      end

      def render_reversed_dates
        render json: { error: "validation_failed", details: { from: [ "must be on or before the end date" ] } },
               status: :unprocessable_entity
      end
  end
end

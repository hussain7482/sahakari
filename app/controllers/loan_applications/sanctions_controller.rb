module LoanApplications
  class SanctionsController < AuthenticatedController
    include DateParams
    include LoanApplicationResponses
    include MoneyLedgerParam

    def create
      application = authorize policy_scope(LoanApplication).find(params[:loan_application_id]), :sanction?
      application.sanction!(
        on: date_param(:date) || Date.current, by: params[:sanctioned_by] || "committee", terms: approved_terms(application),
        pay_ledger: money_ledger(params[:pay_ledger_id]), created_by: Current.user
      )
      render json: loan_application_json(application), status: :created
    end

    private
      def approved_terms(application)
        { principal: params.fetch(:amount, application.amount),
          annual_rate: params.fetch(:annual_rate, application.annual_rate),
          period_months: params.fetch(:period_months, application.period_months) }
      end
  end
end

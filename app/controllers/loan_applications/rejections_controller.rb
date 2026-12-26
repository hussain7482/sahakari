module LoanApplications
  class RejectionsController < AuthenticatedController
    include LoanApplicationResponses

    before_action :set_application

    def create
      @application.reject!(reason: params[:reason])
      render json: loan_application_json(@application), status: :created
    end

    def destroy
      @application.reconsider!
      render json: loan_application_json(@application)
    end

    private
      def set_application
        @application = authorize policy_scope(LoanApplication).find(params[:loan_application_id]), :reject?
      end
  end
end

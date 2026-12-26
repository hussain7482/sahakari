class LoanApplicationsController < AuthenticatedController
  include LoanApplicationResponses

  before_action :set_application, only: %i[show update destroy]

  def index
    authorize LoanApplication
    applications = policy_scope(LoanApplication)
    applications = applications.where(member_id: params[:member_id]) if params[:member_id].present?
    applications = applications.search(params[:q]) if params[:q].present?
    summary = applications.summary
    applications = applications.where(status: params[:status]) if params[:status].present?
    newest_first = applications.includes(:member, :fixed_deposit, :loan, :guarantors).order(id: :desc)
    render_paginated(newest_first, **summary) { |application| loan_application_json(application) }
  end

  def show
    member = @application.member
    render json: loan_application_json(@application).merge(
      member_loans: loans_json(member.loans.running),
      guaranteed_loans: loans_json(@application.loans_guaranteed_by_applicant),
      member_deposits: {
        fixed: member.fixed_deposits.running.order(:id).as_json(only: %i[id deposit_number amount maturity_date]),
        recurring: member.recurring_deposits.running.order(:id).as_json(only: %i[id deposit_number monthly_amount paid_count maturity_date])
      }
    )
  end

  def create
    save_application(authorize(Current.society.loan_applications.new))
    render json: loan_application_json(@application), status: :created
  end

  def update
    save_application(@application)
    render json: loan_application_json(@application)
  end

  def destroy
    @application.destroy!
    head :no_content
  end

  private
    def set_application
      @application = authorize policy_scope(LoanApplication).find(params[:id])
    end

    def save_application(application)
      @application = application
      details = params.require(:loan_application)
      application.assign_attributes(permitted_attributes(application))
      application.member = policy_scope(Member).find(details[:member_id]) if details[:member_id].present?
      application.fixed_deposit = chosen_deposit(details) if details.key?(:fixed_deposit_id)
      application.save_with_guarantors!(guarantor_details(details))
    end

    def chosen_deposit(details)
      policy_scope(FixedDeposit).find(details[:fixed_deposit_id]) if details[:fixed_deposit_id].present?
    end

    def guarantor_details(details)
      return unless details.key?(:guarantors)

      details.permit(guarantors: %i[member_id name phone address]).fetch(:guarantors, []).map do |guarantor|
        member = policy_scope(Member).find(guarantor[:member_id]) if guarantor[:member_id].present?
        guarantor.to_h.symbolize_keys.except(:member_id).merge(member: member)
      end
    end

    def loans_json(loans)
      loans.includes(:member).order(:id).map do |loan|
        loan.as_json(only: %i[id loan_number outstanding]).merge(state: loan.state, borrower: loan.member.full_name)
      end
    end
end

class LoanApplicationPolicy < ApplicationPolicy
  def index? = true
  def show? = true
  def create? = handles_loans?
  def update? = handles_loans?
  def destroy? = handles_loans?
  def sanction? = handles_loans?
  def reject? = handles_loans?

  def permitted_attributes
    %i[
      loan_type amount period_months annual_rate application_date purpose business_name community work_address
      monthly_income family_income monthly_expenses eligible_amount security report
    ]
  end

  private
    def handles_loans? = user.can?("loans.give")
end

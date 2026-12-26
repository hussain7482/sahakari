module LoanApplicationResponses
  LOAN_APPLICATION_FIELDS = %i[
    id application_number status loan_type amount period_months annual_rate application_date purpose business_name community
    work_address monthly_income family_income monthly_expenses eligible_amount security report
    sanctioned_by sanctioned_on rejection_reason
  ].freeze

  private
    def loan_application_json(application)
      application.as_json(only: LOAN_APPLICATION_FIELDS).merge(
        member: application.member.as_json(only: %i[id member_number full_name phone]),
        fixed_deposit: application.fixed_deposit&.as_json(only: %i[id deposit_number amount annual_rate]),
        loan: application.loan&.as_json(only: %i[id loan_number principal annual_rate period_months outstanding]),
        guarantors: application.guarantors.map { |guarantor| guarantor.as_json(only: %i[id member_id name phone address]) }
      )
    end
end

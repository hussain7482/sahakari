module Platform
  class SocietiesController < BaseController
    SOCIETY_FIELDS = %i[
      name code address pincode registration_number phone email
      financial_year_start_month books_start_date
      loan_interest_rate fd_loan_rate_premium fd_loan_limit_percent early_closure_rate_cut
      share_money_amount admission_fee sample_data
    ].freeze

    def index
      render_paginated(Society.order(:name)) { |society| serialize(society) }
    end

    def show
      render json: serialize(Society.find(params[:id]))
    end

    # Creates the society, its built-in ledgers, number sequences, starter rates,
    # starter roles and the first admin. The temporary password appears only in this response.
    def create
      body = params.require(:society)
      result = SocietyOnboarding.new(
        society_params: body.permit(*SOCIETY_FIELDS),
        admin_username: params.require(:admin_username),
        opening_balances: params.fetch(:opening_balances, {}).permit(*Ledger::BUILT_IN.map(&:first)).to_h
      ).call

      render json: {
        society: serialize(result.society),
        admin: { id: result.admin.id, username: result.admin.username },
        temporary_password: result.temporary_password
      }, status: :created
    end

    # Switch a society on or off, or fix its details. Nothing is ever deleted.
    def update
      society = Society.find(params[:id])
      society.update!(params.require(:society).permit(*SOCIETY_FIELDS, :active))
      render json: serialize(society)
    end

    private

    def serialize(society)
      society.as_json(only: [ :id, :active, *SOCIETY_FIELDS ])
    end
  end
end

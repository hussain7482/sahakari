class SettingsController < AuthenticatedController
  DETAIL_FIELDS = %i[
    name local_name registration_number address local_address pincode phone email books_start_date
    loan_interest_rate fd_loan_rate_premium fd_loan_limit_percent early_closure_rate_cut
    share_money_amount admission_fee
  ].freeze
  RATE_FIELDS = %i[period_months annual_rate].freeze

  before_action :set_society

  def show
    render json: settings_json
  end

  def update
    @society.update_settings!(details: settings_params.slice(*DETAIL_FIELDS), rates: submitted_rates)
    render json: settings_json
  end

  private
    def set_society
      @society = authorize Current.society
    end

    def settings_params
      @settings_params ||= params.require(:settings).permit(
        *DETAIL_FIELDS, fixed_deposit_rates: RATE_FIELDS, recurring_deposit_rates: RATE_FIELDS
      )
    end

    def submitted_rates
      { fixed: settings_params[:fixed_deposit_rates], recurring: settings_params[:recurring_deposit_rates] }.compact
    end

    def settings_json
      @society.as_json(only: [ :id, :code, :financial_year_start_month, *DETAIL_FIELDS ]).merge(
        fixed_deposit_rates: rates_json(@society.rate_slabs.fixed),
        recurring_deposit_rates: rates_json(@society.rate_slabs.recurring)
      )
    end

    def rates_json(rate_slabs)
      rate_slabs.order(:period_months).as_json(only: RATE_FIELDS)
    end
end

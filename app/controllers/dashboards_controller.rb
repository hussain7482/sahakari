class DashboardsController < AuthenticatedController
  VOUCHER_FIELDS = %i[id voucher_number kind voucher_date narration amount].freeze

  def show
    authorize :dashboard
    dashboard = Dashboard.new(Current.society)
    render json: {
      setup: dashboard.setup, members: dashboard.member_count, **money_json(dashboard),
      attention: dashboard.attention.map { |kind, deposit| attention_json(kind, deposit) },
      attention_count: dashboard.attention_count,
      recent: policy(:dashboard).view_entries? ? dashboard.recent_vouchers.as_json(only: VOUCHER_FIELDS) : []
    }
  end

  private
    def money_json(dashboard)
      return { cash_and_bank: nil, member_deposits: nil, profit_this_year: nil } unless policy(:dashboard).view_money?
      { cash_and_bank: dashboard.cash_and_bank, member_deposits: dashboard.member_deposits,
        profit_this_year: dashboard.profit_this_year }
    end

    def attention_json(kind, deposit)
      { kind: kind, id: deposit.id, deposit_number: deposit.deposit_number, member_name: deposit.member.full_name,
        **attention_details(kind, deposit) }
    end

    def attention_details(kind, deposit)
      case kind
      when :rd_due
        { date: deposit.next_due_date, amount: deposit.monthly_amount * deposit.due_count,
          due_count: deposit.due_count, late_count: deposit.late_count }
      when :rd_matured
        { date: deposit.maturity_date, amount: deposit.quote(Date.current).total }
      else
        { date: deposit.maturity_date, amount: deposit.maturity_amount }
      end
    end
end

module TermDepositClosing
  extend ActiveSupport::Concern

  included do
    include DateParams
    include MoneyLedgerParam
  end

  private
    def quote_json(deposit)
      closing_date = date_param(:on) || Date.current
      deposit.ensure_closable!(closing_date)
      quote = deposit.quote(closing_date)
      { on: closing_date, **quote.to_h, total: quote.total }
    end

    def close_deposit!(deposit)
      closing_date = date_param(:date) || Date.current
      authorize deposit, closing_date < deposit.maturity_date ? :close_early? : :pay_out?
      deposit.close!(on: closing_date, pay_ledger: money_ledger(params[:pay_ledger_id]), created_by: Current.user)
    end
end

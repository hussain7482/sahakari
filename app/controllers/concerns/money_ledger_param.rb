module MoneyLedgerParam
  extend ActiveSupport::Concern

  class NotAMoneyLedger < StandardError; end

  included do
    rescue_from NotAMoneyLedger do
      render json: { error: "validation_failed", details: { pay_ledger_id: [ "must be a cash or bank ledger" ] } },
             status: :unprocessable_entity
    end
  end

  private
    def money_ledger(id)
      policy_scope(Ledger).holding_money.find_by(id: id) || raise(NotAMoneyLedger)
    end
end

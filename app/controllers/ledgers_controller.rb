class LedgersController < AuthenticatedController
  LEDGER_FIELDS = %i[
    id code name ledger_type subtype note system_locked manual_entry_allowed active
  ].freeze

  before_action :set_ledger, only: %i[show update destroy]

  def index
    authorize Ledger
    ledgers = policy_scope(Ledger).with_net_debit.order(:ledger_type, :name, :id)
    ledgers = ledgers.where(ledger_type: params[:ledger_type]) if params[:ledger_type].present?
    render_paginated(ledgers) { |ledger| ledger_json(ledger) }
  end

  def show
    render json: ledger_json(@ledger)
  end

  def create
    ledger = authorize Current.society.ledgers.new
    ledger.update!(permitted_attributes(ledger))
    render json: ledger_json(ledger), status: :created
  end

  def update
    @ledger.update!(permitted_attributes(@ledger))
    render json: ledger_json(@ledger)
  end

  def destroy
    @ledger.destroy!
    head :no_content
  end

  private
    def set_ledger
      @ledger = authorize policy_scope(Ledger).find(params[:id])
    end

    def ledger_json(ledger)
      json = ledger.as_json(only: LEDGER_FIELDS)
      return json unless policy(ledger).view_balances?

      json.merge(opening_balance: ledger.opening_balance, balance: ledger.balance)
    end
end

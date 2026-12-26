class VouchersController < AuthenticatedController
  include DateParams
  include VoucherResponses

  def index
    authorize Voucher
    vouchers = policy_scope(Voucher).between(date_param(:from), date_param(:to))
    vouchers = vouchers.search(params[:q]) if params[:q].present?
    totals = vouchers.money_totals
    vouchers = vouchers.where(kind: params[:kind]) if params[:kind].present?
    newest_first = vouchers.includes(:created_by, :reversal, entries: :ledger).order(voucher_date: :desc, id: :desc)
    render_paginated(newest_first, totals: totals) { |voucher| voucher_json(voucher) }
  end

  def show
    render json: voucher_json(authorize(policy_scope(Voucher).find(params[:id])))
  end

  def create
    authorize Voucher
    voucher = Voucher.post_manual!(
      society: Current.society, created_by: Current.user,
      debit_ledger: chosen_ledger(:debit_ledger_id), credit_ledger: chosen_ledger(:credit_ledger_id),
      **voucher_params.to_h.symbolize_keys.with_defaults(amount: nil, narration: nil, voucher_date: nil)
    )
    render json: voucher_json(voucher), status: :created
  end

  private
    def voucher_params
      params.require(:voucher).permit(:amount, :narration, :voucher_date)
    end

    def chosen_ledger(key)
      policy_scope(Ledger).find(params.require(:voucher).require(key))
    end
end

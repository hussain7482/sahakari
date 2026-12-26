class MemberVouchersController < AuthenticatedController
  include DateParams
  include MemberVoucherResponses
  include MoneyLedgerParam

  before_action :set_voucher, only: %i[show update destroy]

  def index
    authorize MemberVoucher
    vouchers = policy_scope(MemberVoucher)
    vouchers = vouchers.where(member_id: params[:member_id]) if params[:member_id].present?
    vouchers = vouchers.where(voucher_date: date_param(:date)) if params[:date].present?
    vouchers = vouchers.search(params[:q]) if params[:q].present?
    summary = vouchers.summary
    vouchers = vouchers.where(status: params[:status]) if params[:status].present?
    newest_first = vouchers.includes(:member, :account_ledger, :pay_ledger).order(voucher_date: :desc, id: :desc)
    render_paginated(newest_first, **summary) { |voucher| member_voucher_json(voucher) }
  end

  def show
    render json: member_voucher_json(@voucher)
  end

  def create
    voucher = authorize Current.society.member_vouchers.new
    voucher.update!(voucher_attributes(voucher))
    render json: member_voucher_json(voucher), status: :created
  end

  def update
    @voucher.revise!(voucher_attributes(@voucher), revised_by: Current.user)
    render json: member_voucher_json(@voucher)
  end

  def destroy
    @voucher.destroy!
    head :no_content
  end

  private
    def set_voucher
      @voucher = authorize policy_scope(MemberVoucher).find(params[:id])
    end

    def voucher_attributes(voucher)
      details = params.require(:member_voucher)
      attributes = permitted_attributes(voucher).to_h
      attributes[:member] = policy_scope(Member).find(details[:member_id]) if details[:member_id].present?
      attributes[:account_ledger] = policy_scope(Ledger).find(details[:account_ledger_id]) if details[:account_ledger_id].present?
      attributes[:pay_ledger] = money_ledger(details[:pay_ledger_id]) if details[:pay_ledger_id].present?
      attributes
    end
end

module MemberVouchers
  class PaymentsController < AuthenticatedController
    include DateParams
    include MemberVoucherResponses

    def create
      voucher = authorize policy_scope(MemberVoucher).find(params[:member_voucher_id]), :pay?
      voucher.pay!(on: date_param(:date) || Date.current, created_by: Current.user)
      render json: member_voucher_json(voucher), status: :created
    end
  end
end

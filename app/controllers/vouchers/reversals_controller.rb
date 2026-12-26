module Vouchers
  class ReversalsController < AuthenticatedController
    include VoucherResponses

    def create
      voucher = authorize policy_scope(Voucher).find(params[:voucher_id]), :reverse?
      render json: voucher_json(voucher.reverse!(created_by: Current.user, reason: params[:reason])), status: :created
    end
  end
end

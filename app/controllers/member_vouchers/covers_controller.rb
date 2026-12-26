module MemberVouchers
  class CoversController < AuthenticatedController
    include DateParams
    include MemberVoucherResponses

    def show
      authorize MemberVoucher, :index?
      cover = VoucherDayCover.new(policy_scope(MemberVoucher), date_param(:date) || Date.current)
      render json: { date: cover.date, totals: cover.totals, vouchers: cover.vouchers.map { |voucher| member_voucher_json(voucher) } }
    end
  end
end

module MemberVoucherResponses
  MEMBER_VOUCHER_FIELDS = %i[
    id voucher_number voucher_type status voucher_date paid_on account_number amount notes cheque_number narration posted_voucher_id
  ].freeze

  private
    def member_voucher_json(voucher)
      voucher.as_json(only: MEMBER_VOUCHER_FIELDS).merge(
        member: voucher.member.as_json(only: %i[id member_number full_name phone]),
        account_ledger: voucher.account_ledger.as_json(only: %i[id code name]),
        pay_ledger: voucher.pay_ledger.as_json(only: %i[id code name subtype])
      )
    end
end

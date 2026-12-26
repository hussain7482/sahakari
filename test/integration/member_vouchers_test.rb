require "test_helper"

class MemberVouchersTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2026, 12, 26, 12)
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "a voucher reaches the books only when it is paid" do
    create_voucher(amount: 700, notes: { "500" => 1, "200" => "1", "100" => 0 })
    assert_response :created
    assert_equal [ "MV-0001", "pending", "M-0001", { "500" => 1, "200" => 1 } ],
                 response.parsed_body.values_at("voucher_number", "status", "account_number", "notes")
    assert_equal 0, Voucher.count

    pay(MemberVoucher.sole)
    assert_response :created
    assert_equal [ "paid", "2026-12-26" ], response.parsed_body.values_at("status", "paid_on")
    assert_equal [ 5700, 700 ], [ ledgers(:sunrise_cash).balance, ledgers(:sunrise_savings).balance ]
    get "/members/#{members(:sunrise_ramesh).id}", headers: @cashier_headers
    assert_equal "700.0", response.parsed_body.dig("savings", "savings_account")

    pay(MemberVoucher.sole)
    assert_response :unprocessable_entity
    assert_equal 1, Voucher.count
  end

  test "money cannot be paid out beyond the member's own balance" do
    paid_voucher(amount: 500)
    paid_voucher(amount: 900, member_id: members(:sunrise_lata).id)
    withdrawal = saved_voucher(voucher_type: "debit", amount: 500.01)

    pay(withdrawal)
    assert_response :unprocessable_entity
    assert_equal [ "amount" ], response.parsed_body["details"].keys
    assert_equal [ "pending", 2 ], [ withdrawal.reload.status, Voucher.count ]

    pay(saved_voucher(voucher_type: "debit", amount: 500))
    assert_response :created
    assert_equal 0, members(:sunrise_ramesh).savings_balance
  end

  test "rejects bad details" do
    { amount: 0, voucher_type: "gift", voucher_date: "", notes: { "500" => 3 } }.each do |field, value|
      create_voucher(field => value)
      assert_response :unprocessable_entity
      assert_equal [ field.to_s ], response.parsed_body["details"].keys
    end
    %i[sunrise_fd sunrise_loans sunrise_bank].each do |ledger|
      create_voucher(account_ledger_id: ledgers(ledger).id)
      assert_equal [ "account_ledger" ], response.parsed_body["details"].keys, ledger
    end
    create_voucher(notes: { "3" => 200, "x" => 1 })
    assert_response :unprocessable_entity
    assert_equal 0, MemberVoucher.count
  end

  test "a bank voucher keeps the cheque number and drops the notes" do
    create_voucher(pay_ledger_id: ledgers(:sunrise_bank).id, cheque_number: "00123", notes: { "500" => 9 })
    assert_equal [ "00123", {} ], response.parsed_body.values_at("cheque_number", "notes")
    create_voucher(cheque_number: "00123")
    assert_nil response.parsed_body["cheque_number"]
  end

  test "correcting a paid voucher reverses the old entry and posts a new one" do
    voucher = paid_voucher(amount: 500)
    revise(voucher, amount: 450)

    assert_response :success
    assert_equal [ "paid", "450.0" ], response.parsed_body.values_at("status", "amount")
    assert_equal [ 3, 450, 5450 ], [ Voucher.count, ledgers(:sunrise_savings).balance, ledgers(:sunrise_cash).balance ]

    revise(voucher, narration: "Monthly savings")
    assert_response :success
    assert_equal 3, Voucher.count
  end

  test "a correction that would overdraw the account changes nothing" do
    paid_voucher(amount: 500)
    withdrawal = paid_voucher(voucher_type: "debit", amount: 300)
    revise(withdrawal, amount: 501)

    assert_response :unprocessable_entity
    assert_equal [ 300, "paid", 2, 200 ], [ withdrawal.reload.amount, withdrawal.status, Voucher.count, ledgers(:sunrise_savings).balance ]
  end

  test "lowering or reversing a deposit cannot leave the account overdrawn" do
    deposit = paid_voucher(amount: 500)
    paid_voucher(voucher_type: "debit", amount: 400)

    revise(deposit, amount: 300)
    assert_response :unprocessable_entity
    post "/vouchers/#{deposit.posted_voucher_id}/reversal", headers: @admin_headers
    assert_response :unprocessable_entity
    revise(deposit, member_id: members(:sunrise_lata).id)
    assert_response :unprocessable_entity
    assert_equal [ 100, 0 ], [ members(:sunrise_ramesh).savings_balance, members(:sunrise_lata).savings_balance ]

    revise(deposit, amount: 450)
    assert_response :success
    assert_equal 50, members(:sunrise_ramesh).savings_balance
  end

  test "reversing the entry makes the voucher unpaid again" do
    voucher = paid_voucher(amount: 500)
    post "/vouchers/#{voucher.posted_voucher_id}/reversal", headers: @admin_headers

    assert_response :created
    assert_equal [ "pending", nil, 0 ], [ voucher.reload.status, voucher.paid_on, ledgers(:sunrise_savings).balance ]
    delete "/member_vouchers/#{voucher.id}", headers: @admin_headers
    assert_response :unprocessable_entity
  end

  test "only an unpaid voucher can be deleted" do
    pending = saved_voucher
    delete "/member_vouchers/#{pending.id}", headers: @admin_headers
    assert_response :no_content
    delete "/member_vouchers/#{paid_voucher.id}", headers: @admin_headers
    assert_response :unprocessable_entity
  end

  test "lists with totals and prints the day cover" do
    paid_voucher(amount: 500)
    paid_voucher(voucher_type: "debit", amount: 200, pay_ledger_id: ledgers(:sunrise_bank).id)
    saved_voucher(amount: 50, voucher_date: "2026-12-20", narration: "Festival")

    get "/member_vouchers", headers: @cashier_headers
    assert_equal({ "all" => 3, "pending" => 1, "paid" => 2 }, response.parsed_body["counts"])
    assert_equal({ "pending" => "50.0", "credit" => "500.0", "debit" => "200.0" }, response.parsed_body["totals"])
    get "/member_vouchers", params: { q: "festival", status: "pending", date: "2026-12-20" }, headers: @cashier_headers
    assert_equal [ "MV-0003" ], response.parsed_body["data"].pluck("voucher_number")

    get "/member_vouchers/cover", params: { date: "2026-12-26" }, headers: @cashier_headers
    assert_equal({ "count" => 1, "amount" => "200.0", "cash" => "0.0", "bank" => "200.0" }, response.parsed_body.dig("totals", "debit"))
    assert_equal %w[MV-0001 MV-0002], response.parsed_body["vouchers"].pluck("voucher_number")
  end

  test "keeps cashiers and other societies out" do
    voucher = saved_voucher
    create_voucher(headers: @cashier_headers)
    assert_response :forbidden
    pay(voucher, headers: @cashier_headers)
    assert_response :forbidden

    lakeview_headers = staff_headers_for(users(:lakeview_admin))
    pay(voucher, headers: lakeview_headers)
    assert_response :not_found
    delete "/member_vouchers/#{voucher.id}", headers: lakeview_headers
    assert_response :not_found
    create_voucher(member_id: members(:lakeview_sita).id)
    assert_response :not_found
  end

  private
    def create_voucher(headers: @admin_headers, **details)
      post "/member_vouchers", headers: headers, as: :json, params: { member_voucher: {
        member_id: members(:sunrise_ramesh).id, voucher_type: "credit", voucher_date: "2026-12-26", amount: 600,
        account_ledger_id: ledgers(:sunrise_savings).id, pay_ledger_id: ledgers(:sunrise_cash).id, **details
      } }
    end

    def saved_voucher(**details)
      create_voucher(**details)
      assert_response :created
      MemberVoucher.last
    end

    def paid_voucher(**details)
      saved_voucher(**details).tap do |voucher|
        pay(voucher)
        assert_response :created
        voucher.reload
      end
    end

    def pay(voucher, headers: @admin_headers, **details)
      post "/member_vouchers/#{voucher.id}/payment", params: details, headers: headers, as: :json
    end

    def revise(voucher, **details)
      patch "/member_vouchers/#{voucher.id}", params: { member_voucher: details }, headers: @admin_headers, as: :json
    end
end

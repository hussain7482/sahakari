require "test_helper"

class VouchersTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2026, 12, 26, 12)
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "records money in as balanced entries" do
    post_voucher(debit: :sunrise_cash, credit: :sunrise_admission, amount: 100.5)

    assert_response :created
    assert_equal [ "V-0001", "money_in", "100.5" ], response.parsed_body.values_at("voucher_number", "kind", "amount")
    assert_equal [ %w[100.5 0.0], %w[0.0 100.5] ], response.parsed_body["entries"].map { |entry| entry.values_at("debit", "credit") }
    assert_equal "sunrise.admin", response.parsed_body.dig("created_by", "username")
  end

  test "the kind follows from the ledgers" do
    { %i[sunrise_repairs sunrise_cash] => "money_out", %i[sunrise_bank sunrise_cash] => "transfer",
      %i[sunrise_repairs sunrise_admission] => "adjustment" }.each do |(debit, credit), kind|
      post_voucher(debit: debit, credit: credit)
      assert_equal kind, response.parsed_body["kind"]
    end
  end

  test "rejects unusable amounts, dates and narrations without using a number" do
    [ 0, -5, "abc", "12abc", 1.005, "1000000000000" ].each do |amount|
      post_voucher(amount: amount)
      assert_response :unprocessable_entity, "amount #{amount}"
      assert_includes response.parsed_body["details"].keys, "amount"
    end
    [ "2026-12-27", "2026-03-31", "nonsense", nil ].each do |date|
      post_voucher(voucher_date: date)
      assert_response :unprocessable_entity, "date #{date}"
      assert_equal [ "voucher_date" ], response.parsed_body["details"].keys
    end
    post_voucher(narration: " ")
    assert_response :unprocessable_entity
    assert_equal 0, number_sequences(:sunrise_vouchers).reload.last_value
  end

  test "rejects the same ledger twice and ledgers closed to manual entry" do
    post_voucher(debit: :sunrise_cash, credit: :sunrise_cash)
    assert_equal [ "credit_ledger" ], response.parsed_body["details"].keys

    post_voucher(debit: :sunrise_cash, credit: :sunrise_fd)
    assert_response :unprocessable_entity
    assert_equal [ "credit_ledger" ], response.parsed_body["details"].keys
  end

  test "another society's ledgers and vouchers are not found" do
    post_voucher(debit: :lakeview_cash)
    assert_response :not_found

    voucher = Voucher.post!(
      society: societies(:sunrise), created_by: users(:sunrise_admin), voucher_date: Date.current, narration: "Fee",
      entries: [ { ledger: ledgers(:sunrise_cash), debit: 5 }, { ledger: ledgers(:sunrise_admission), credit: 5 } ]
    )
    lakeview_headers = staff_headers_for(users(:lakeview_admin))
    get "/vouchers/#{voucher.id}", headers: lakeview_headers
    assert_response :not_found
    post "/vouchers/#{voucher.id}/reversal", headers: lakeview_headers
    assert_response :not_found
    get "/vouchers", headers: lakeview_headers
    assert_empty response.parsed_body["data"]
  end

  test "filters the daybook and totals the period" do
    post_voucher(amount: 100, voucher_date: "2026-12-01", narration: "Joining fee")
    post_voucher(amount: 40, voucher_date: "2026-12-10", debit: :sunrise_repairs, credit: :sunrise_cash, narration: "Roof")
    post_voucher(amount: 7, voucher_date: "2026-11-01")

    get "/vouchers", params: { from: "2026-12-01", to: "2026-12-31" }, headers: @admin_headers
    assert_equal %w[V-0002 V-0001], response.parsed_body["data"].pluck("voucher_number")
    assert_equal({ "money_in" => "100.0", "money_out" => "40.0" }, response.parsed_body["totals"])

    get "/vouchers", params: { kind: "money_out" }, headers: @admin_headers
    assert_equal [ "Roof" ], response.parsed_body["data"].pluck("narration")

    get "/vouchers", params: { q: "joining" }, headers: @admin_headers
    assert_equal [ "V-0001" ], response.parsed_body["data"].pluck("voucher_number")

    get "/vouchers", params: { from: "abc" }, headers: @admin_headers
    assert_response :bad_request
  end

  test "a reversal cancels the voucher once" do
    post_voucher(amount: 100)
    voucher_id = response.parsed_body["id"]

    post "/vouchers/#{voucher_id}/reversal", params: { reason: "Typed twice" }, headers: @admin_headers, as: :json
    assert_response :created
    reversal = response.parsed_body
    assert_equal [ "money_out", "Reversal of V-0001: Typed twice", voucher_id ], reversal.values_at("kind", "narration", "reversal_of_id")
    assert_equal 5000, ledgers(:sunrise_cash).balance

    get "/vouchers/#{voucher_id}", headers: @admin_headers
    assert_equal reversal["id"], response.parsed_body["reversed_by_id"]

    [ voucher_id, reversal["id"] ].each do |id|
      post "/vouchers/#{id}/reversal", headers: @admin_headers
      assert_response :unprocessable_entity
    end
    assert_equal 2, Voucher.count
  end

  test "posted vouchers cannot be changed or deleted" do
    post_voucher
    voucher = Voucher.last

    assert_raises(ActiveRecord::ReadOnlyRecord) { voucher.update!(narration: "Changed") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { voucher.destroy! }
    assert_raises(ActiveRecord::ReadOnlyRecord) { voucher.entries.first.update!(debit: 1) }
  end

  test "unbalanced entries are refused" do
    assert_raises(ActiveRecord::RecordInvalid) do
      Voucher.post!(society: societies(:sunrise), created_by: users(:sunrise_admin), voucher_date: Date.current, narration: "Bad",
                    entries: [ { ledger: ledgers(:sunrise_cash), debit: 10 }, { ledger: ledgers(:sunrise_admission), credit: 9 } ])
    end
  end

  test "ledger balances and statements follow the vouchers" do
    post_voucher(amount: 100, voucher_date: "2026-11-05")
    post_voucher(amount: 30, voucher_date: "2026-12-05", debit: :sunrise_repairs, credit: :sunrise_cash)
    post_voucher(amount: 20, voucher_date: "2026-12-02")

    get "/ledgers", headers: @admin_headers
    balances = response.parsed_body["data"].to_h { |ledger| ledger.values_at("name", "balance") }
    assert_equal %w[5090.0 120.0 30.0], balances.values_at("Cash in Hand", "Admission Fees", "Repairs")

    get "/ledgers/#{ledgers(:sunrise_cash).id}/statement", params: { from: "2026-12-01", to: "2026-12-31" }, headers: @admin_headers
    assert_equal %w[5100.0 5090.0], response.parsed_body.values_at("opening_balance", "closing_balance")
    assert_equal %w[5120.0 5090.0], response.parsed_body["data"].pluck("balance")
    assert_equal [ [ "Admission Fees" ], [ "Repairs" ] ], response.parsed_body["data"].pluck("other_ledgers")

    get "/ledgers/#{ledgers(:sunrise_cash).id}/statement", params: { limit: 1, page: 3 }, headers: @admin_headers
    assert_equal [ "5090.0" ], response.parsed_body["data"].pluck("balance")

    get "/ledgers/#{ledgers(:sunrise_admission).id}/statement", headers: @admin_headers
    assert_equal %w[100.0 120.0], response.parsed_body["data"].pluck("balance")
  end

  test "a ledger with entries cannot be deleted" do
    post_voucher(debit: :sunrise_repairs, credit: :sunrise_cash)

    delete "/ledgers/#{ledgers(:sunrise_repairs).id}", headers: @admin_headers
    assert_response :unprocessable_entity
    assert Ledger.exists?(ledgers(:sunrise_repairs).id)
  end

  test "cashiers cannot see the daybook, post or reverse" do
    post_voucher
    voucher_id = response.parsed_body["id"]

    post_voucher(headers: @cashier_headers)
    assert_response :forbidden
    post "/vouchers/#{voucher_id}/reversal", headers: @cashier_headers
    assert_response :forbidden
    [ "/vouchers", "/vouchers/#{voucher_id}", "/ledgers/#{ledgers(:sunrise_cash).id}/statement" ].each do |path|
      get path, headers: @cashier_headers
      assert_response :forbidden, path
    end
  end

  private
    def post_voucher(debit: :sunrise_cash, credit: :sunrise_admission, headers: @admin_headers, **details)
      voucher = { amount: 10, voucher_date: "2026-12-26", narration: "Fee", **details,
                  debit_ledger_id: ledgers(debit).id, credit_ledger_id: ledgers(credit).id }
      post "/vouchers", params: { voucher: voucher }, headers: headers, as: :json
    end
end

require "test_helper"

class RecurringDepositsTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2026, 12, 26, 12)
    societies(:sunrise).update!(early_closure_rate_cut: 1)
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "opens an RD and collects the first installment" do
    open_deposit(collect_first: true, headers: @cashier_headers)

    assert_response :created
    screen_formula = (1..12).sum { |months| 1000 * (1 + 6.5 / 400)**(4 * months / 12.0) }.round(2)
    assert_equal [ "RD-0001", "6.5", "2027-12-26", 1, 2, "2027-01-26" ],
                 response.parsed_body.values_at("deposit_number", "annual_rate", "maturity_date", "paid_count", "next_number", "next_due_date")
    assert_equal screen_formula, response.parsed_body["maturity_amount"].to_f
    assert_equal [ 6000, 1000 ], [ ledgers(:sunrise_cash).balance, ledgers(:sunrise_rd).balance ]
  end

  test "can start later without collecting" do
    open_deposit(start_date: "2027-01-05")
    assert_response :created
    assert_equal [ 0, 0 ], [ response.parsed_body["paid_count"], response.parsed_body["due_count"] ]

    open_deposit(start_date: "2027-01-05", collect_first: true)
    assert_response :unprocessable_entity
    assert_equal 1, RecurringDeposit.count
  end

  test "counts due and late installments and shows the schedule" do
    deposit = opened(start_date: "2026-10-28")
    get "/recurring_deposits/#{deposit.id}", headers: @cashier_headers

    assert_equal [ 3, 2 ], response.parsed_body.values_at("due_count", "late_count")
    assert_equal %w[late late due upcoming], response.parsed_body["schedule"].first(4).pluck("status")

    collect(deposit, count: 2, headers: @cashier_headers)
    assert_response :created
    assert_equal [ 2, 1, 0 ], response.parsed_body.values_at("paid_count", "due_count", "late_count")
    assert_equal 2000, Voucher.sole.amount
  end

  test "refuses bad collections" do
    deposit = opened(start_date: "2026-04-01", period_months: 6)
    [ 0, 7, -1, "abc", "2x" ].each do |count|
      collect(deposit, count: count, date: "2026-05-01")
      assert_response :unprocessable_entity, "count #{count}"
      assert_equal [ "count" ], response.parsed_body["details"].keys
    end
    [ "2026-10-01", "2026-03-31", "2026-12-27" ].each do |date|
      collect(deposit, date: date)
      assert_equal [ "date" ], response.parsed_body["details"].keys, "date #{date}"
    end
    assert_equal 0, Voucher.count
  end

  test "paying every installment on time pays exactly the promised maturity amount" do
    deposit = opened(start_date: "2026-04-01", period_months: 6)
    (4..9).each { |month| collect(deposit, date: Date.new(2026, month, 1).iso8601) }
    close_deposit(deposit)

    assert_response :created
    assert_equal response.parsed_body["maturity_amount"], response.parsed_body["paid_amount"]
    assert_equal false, response.parsed_body["closed_early"]
    assert_equal 0, ledgers(:sunrise_rd).balance
  end

  test "late money earns less and early money earns no extra" do
    on_time, late, advance = Array.new(3) { opened(start_date: "2026-04-01", period_months: 2) }
    collect(on_time, date: "2026-04-01")
    collect(on_time, date: "2026-05-01")
    collect(late, date: "2026-05-20", count: 2)
    collect(advance, date: "2026-04-01", count: 2)

    quotes = [ on_time, late, advance ].map { |deposit| deposit.reload.quote(Date.current).interest }
    assert_operator quotes[1], :<, quotes[0]
    assert_operator quotes[1], :>, 0
    assert_equal quotes[0], quotes[2]
  end

  test "closing early uses the reduced rate on money actually saved" do
    deposit = opened(start_date: "2026-10-01")
    collect(deposit, date: "2026-10-01")
    collect(deposit, date: "2026-11-01")
    expected_total = [ 86, 55 ].sum { |days| 1000 * (1 + 5.5 / 400)**(4 * days / 365.0) }.round(2)

    get "/recurring_deposits/#{deposit.id}/quote", headers: @cashier_headers
    assert_equal [ "2000.0", "5.5", true, expected_total ],
                 [ *response.parsed_body.values_at("principal", "annual_rate", "premature"), response.parsed_body["total"].to_f ]

    close_deposit(deposit, date: "2026-10-15")
    assert_equal [ "closed_on" ], response.parsed_body["details"].keys
    close_deposit(deposit, headers: @cashier_headers)
    assert_response :forbidden
    close_deposit(deposit)
    assert_equal expected_total, response.parsed_body["paid_amount"].to_f
  end

  test "an RD with nothing collected closes without a voucher" do
    deposit = opened
    close_deposit(deposit)

    assert_response :created
    assert_equal "closed", response.parsed_body["state"]
    assert_equal 0, Voucher.count
    collect(deposit)
    assert_response :unprocessable_entity
  end

  test "reversing the latest collection makes its installments unpaid again" do
    deposit = opened(start_date: "2026-10-01")
    collect(deposit, date: "2026-10-01")
    collect(deposit, date: "2026-12-01", count: 2)
    first, latest = Voucher.order(:id).to_a

    reverse(first)
    assert_response :unprocessable_entity
    reverse(latest)
    assert_response :created
    assert_equal [ 1, 1 ], [ deposit.reload.paid_count, deposit.installments.count ]
    assert_equal 1000, ledgers(:sunrise_rd).balance
    reverse(latest)
    assert_response :unprocessable_entity

    close_deposit(deposit)
    reverse(first)
    assert_response :unprocessable_entity
    reverse(Voucher.last)
    assert_response :unprocessable_entity
  end

  test "lists with totals, dues first" do
    opened(start_date: "2026-12-10")
    behind = opened(start_date: "2026-10-28")
    collect(behind, date: "2026-10-28")
    opened(start_date: "2027-01-01")

    get "/recurring_deposits", params: { state: "running", sort: "dues" }, headers: @cashier_headers
    assert_equal %w[RD-0002 RD-0001 RD-0003], response.parsed_body["data"].pluck("deposit_number")
    assert_equal({ "count" => 3, "amount" => "3000.0" }, response.parsed_body["to_collect"])
    assert_equal response.parsed_body.dig("to_collect", "count"), response.parsed_body["data"].sum { |deposit| deposit["due_count"] }
    assert_equal "1000.0", response.parsed_body["saved"]

    get "/members/#{members(:sunrise_ramesh).id}", headers: @cashier_headers
    assert_equal "1000.0", response.parsed_body.dig("savings", "recurring_deposits")
  end

  test "another society cannot reach them" do
    deposit = opened
    lakeview_headers = staff_headers_for(users(:lakeview_admin))
    get "/recurring_deposits/#{deposit.id}", headers: lakeview_headers
    assert_response :not_found
    collect(deposit, headers: lakeview_headers)
    assert_response :not_found
    close_deposit(deposit, headers: lakeview_headers)
    assert_response :not_found
  end

  private
    def open_deposit(headers: @admin_headers, **details)
      post "/recurring_deposits", headers: headers, as: :json, params: { recurring_deposit: {
        member_id: members(:sunrise_ramesh).id, monthly_amount: 1000, period_months: 12, start_date: "2026-12-26",
        pay_ledger_id: ledgers(:sunrise_cash).id, **details
      } }
    end

    def opened(**details)
      open_deposit(**details)
      RecurringDeposit.last
    end

    def collect(deposit, headers: @admin_headers, **details)
      post "/recurring_deposits/#{deposit.id}/collections", headers: headers, as: :json,
                                                            params: { pay_ledger_id: ledgers(:sunrise_cash).id, **details }
    end

    def close_deposit(deposit, headers: @admin_headers, **details)
      post "/recurring_deposits/#{deposit.id}/closure", headers: headers, as: :json,
                                                        params: { pay_ledger_id: ledgers(:sunrise_cash).id, **details }
    end

    def reverse(voucher)
      post "/vouchers/#{voucher.id}/reversal", headers: @admin_headers
    end
end

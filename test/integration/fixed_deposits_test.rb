require "test_helper"

class FixedDepositsTest < ActionDispatch::IntegrationTest
  setup do
    travel_to Time.zone.local(2026, 12, 26, 12)
    societies(:sunrise).update!(early_closure_rate_cut: 1)
    @admin_headers = staff_headers_for(users(:sunrise_admin))
    @cashier_headers = staff_headers_for(users(:sunrise_cashier))
  end

  test "opens an FD with interest added every three months" do
    open_deposit(period_months: 24, headers: @cashier_headers)

    assert_response :created
    assert_equal [ "FD-0001", "7.5", "2028-12-26", "11602.22", "active" ],
                 response.parsed_body.values_at("deposit_number", "annual_rate", "maturity_date", "maturity_amount", "state")
    assert_equal [ 15_000, 10_000 ], [ ledgers(:sunrise_cash).balance, ledgers(:sunrise_fd).balance ]
  end

  test "maturity falls on the last day of a shorter month" do
    open_deposit(start_date: "2026-08-31", period_months: 6)
    assert_equal "2027-02-28", response.parsed_body["maturity_date"]
  end

  test "rejects bad details without posting" do
    { amount: 0, annual_rate: 101, period_months: 0, start_date: "2026-12-27" }.each do |field, value|
      open_deposit(field => value)
      assert_response :unprocessable_entity
      assert_equal [ field.to_s ], response.parsed_body["details"].keys
    end
    members(:sunrise_ramesh).update!(status: "closed")
    open_deposit
    assert_equal [ "member" ], response.parsed_body["details"].keys
    assert_equal [ 0, 0 ], [ FixedDeposit.count, Voucher.count ]
  end

  test "pays the full amount at maturity and nothing extra afterwards" do
    open_deposit(start_date: "2026-04-01", period_months: 6)
    deposit = FixedDeposit.sole
    assert_equal "matured", deposit.state

    close_deposit(deposit)
    assert_response :created
    assert_equal [ "closed", false, "10378.52", "378.52" ], response.parsed_body.values_at("state", "closed_early", "paid_amount", "paid_interest")
    assert_equal [ 0, 378.52, 4621.48 ], %i[sunrise_fd sunrise_deposit_interest sunrise_cash].map { |name| ledgers(name).balance }

    close_deposit(deposit)
    assert_response :unprocessable_entity
    assert_equal 2, Voucher.count
  end

  test "closing early pays the reduced rate up to the closing date" do
    open_deposit(start_date: "2026-04-01", period_months: 24)
    deposit = FixedDeposit.sole
    expected_interest = (10_000 * (1 + 0.065 / 4)**(4 * 100 / 365.0) - 10_000).round(2)

    get "/fixed_deposits/#{deposit.id}/quote", params: { on: "2026-07-10" }, headers: @cashier_headers
    assert_equal [ true, "6.5", expected_interest ],
                 [ *response.parsed_body.values_at("premature", "annual_rate"), response.parsed_body["interest"].to_f ]

    close_deposit(deposit, date: "2026-07-10")
    assert_equal [ true, expected_interest ], [ response.parsed_body["closed_early"], response.parsed_body["paid_interest"].to_f ]
  end

  test "an FD keeps its agreed terms when settings change" do
    open_deposit(start_date: "2026-04-01")
    societies(:sunrise).update!(early_closure_rate_cut: 5)

    assert_equal 6.5, FixedDeposit.sole.quote(Date.new(2026, 5, 1)).annual_rate
  end

  test "closing on the opening day returns the money without interest" do
    open_deposit
    close_deposit(FixedDeposit.sole)

    assert_response :created
    assert_equal "0.0", response.parsed_body["paid_interest"]
    assert_equal 5000, ledgers(:sunrise_cash).balance
  end

  test "refuses closing dates outside the deposit" do
    open_deposit(start_date: "2026-12-01")
    [ "2026-11-30", "2026-12-27" ].each do |date|
      close_deposit(FixedDeposit.sole, date: date)
      assert_response :unprocessable_entity
      assert_equal [ "closed_on" ], response.parsed_body["details"].keys
    end
  end

  test "FD vouchers cannot be reversed from the daybook" do
    open_deposit
    post "/vouchers/#{Voucher.sole.id}/reversal", headers: @admin_headers
    assert_response :unprocessable_entity
  end

  test "cashiers cannot close deposits" do
    open_deposit
    close_deposit(FixedDeposit.sole, headers: @cashier_headers)
    assert_response :forbidden
  end

  test "lists by state and search with a summary" do
    open_deposit(start_date: "2026-04-01", period_months: 6)
    open_deposit(start_date: "2026-04-10", period_months: 9)
    open_deposit(amount: 500, member: :sunrise_lata)

    get "/fixed_deposits", params: { state: "matured" }, headers: @cashier_headers
    assert_equal [ "FD-0001" ], response.parsed_body["data"].pluck("deposit_number")
    assert_equal({ "all" => 3, "active" => 2, "matured" => 1, "closed" => 0 }, response.parsed_body["counts"])
    assert_equal [ "20500.0", 1 ], [ response.parsed_body["held"], response.parsed_body.dig("due_soon", "count") ]

    get "/fixed_deposits", params: { q: "lata" }, headers: @cashier_headers
    assert_equal [ "FD-0003" ], response.parsed_body["data"].pluck("deposit_number")
  end

  test "another society cannot see, use or close them" do
    open_deposit
    deposit = FixedDeposit.sole
    lakeview_headers = staff_headers_for(users(:lakeview_admin))
    [ "/fixed_deposits/#{deposit.id}", "/fixed_deposits/#{deposit.id}/quote" ].each do |path|
      get path, headers: lakeview_headers
      assert_response :not_found
    end
    close_deposit(deposit, headers: lakeview_headers)
    assert_response :not_found
    open_deposit(member: :lakeview_sita)
    assert_response :not_found
  end

  private
    def open_deposit(member: :sunrise_ramesh, headers: @admin_headers, **details)
      post "/fixed_deposits", headers: headers, as: :json, params: { fixed_deposit: {
        member_id: members(member).id, amount: 10_000, period_months: 12, start_date: "2026-12-26",
        pay_ledger_id: ledgers(:sunrise_cash).id, **details
      } }
    end

    def close_deposit(deposit, headers: @admin_headers, **details)
      post "/fixed_deposits/#{deposit.id}/closure", params: { pay_ledger_id: ledgers(:sunrise_cash).id, **details }, headers: headers, as: :json
    end
end
